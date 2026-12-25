#!/usr/bin/env bash
# Usage: refresh.sh [service]   (no argument: all services)
set -euo pipefail

# renovate: datasource=maven depName=org.openapitools:openapi-generator-cli
generator_version=7.28.0
# renovate: datasource=github-tags depName=Azure/azure-rest-api-specs
specs_commit=6c9cbe1b656158821552dcc822fd366d018680a7

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cache_dir="${XDG_CACHE_HOME:-$HOME/.cache}/openapi-generator-cli"
jar="$cache_dir/openapi-generator-cli-$generator_version.jar"
mkdir -p "$cache_dir"

# The one place services are listed; compute must stay first (its runtime modules seed cerulean-core).
# key|spec_files (comma-separated paths under specification/)|ops (regexes over operationIds to keep: only these paths and the
# schemas they reach are generated, to keep Model.hs small)|module suffix
services=(
	'compute|compute/resource-manager/Microsoft.Compute/Compute/stable/2026-04-01/ComputeRP.json,compute/resource-manager/Microsoft.Compute/Compute/stable/2026-03-02/DiskRP.json|[""]|Compute'
	'containerservice|containerservice/resource-manager/Microsoft.ContainerService/aks/stable/2026-09-01/managedClusters.json|[""]|ContainerService'
	'sql|sql/resource-manager/Microsoft.Sql/SQL/stable/2025-01-01/servers.json,sql/resource-manager/Microsoft.Sql/SQL/stable/2025-01-01/databases.json,sql/resource-manager/Microsoft.Sql/SQL/stable/2025-01-01/firewallRules.json|[""]|Sql'
	'storage|storage/resource-manager/Microsoft.Storage/Storage/stable/2026-09-01/openapi.json|[""]|Storage'
	'containerapps|app/resource-manager/Microsoft.App/ContainerApps/stable/2026-07-01/openapi.json|[""]|ContainerApps'
	'servicebus|servicebus/resource-manager/Microsoft.ServiceBus/ServiceBus/stable/2026-01-01/servicebus.json|[""]|ServiceBus'
	'network|network/resource-manager/Microsoft.Network/Network/stable/2026-05-01/virtualNetwork.json,network/resource-manager/Microsoft.Network/Network/stable/2026-05-01/loadBalancer.json|[""]|Network'
	'resources|resources/resource-manager/Microsoft.Resources/resources/stable/2025-04-01/resources.json,resources/resource-manager/Microsoft.Resources/deployments/stable/2026-06-01/deployments.json|[""]|Resources'
	'keyvault|keyvault/resource-manager/Microsoft.KeyVault/KeyVault/stable/2026-05-15/openapi.json|[""]|KeyVault'
	'containerregistry|containerregistry/resource-manager/Microsoft.ContainerRegistry/Registry/stable/2026-11-01/containerregistry.json|[""]|ContainerRegistry'
	'authorization|authorization/resource-manager/Microsoft.Authorization/Authorization/stable/2022-04-01/authorization-RoleAssignmentsCalls.json,authorization/resource-manager/Microsoft.Authorization/Authorization/stable/2022-04-01/authorization-RoleDefinitionsCalls.json|[""]|Authorization'
	'msi|msi/resource-manager/Microsoft.ManagedIdentity/ManagedIdentity/stable/2024-11-30/ManagedIdentity.json|[""]|Msi'
)

if test "$#" -eq 0; then
	for row in "${services[@]}"; do
		"${BASH_SOURCE[0]}" "${row%%|*}"
	done
	exit 0
fi

key="$1"
for row in "${services[@]}"; do
	if test "${row%%|*}" = "$key"; then
		IFS='|' read -r _ spec_file ops svc <<<"$row"
	fi
done
if test -z "${svc:-}"; then
	echo "usage: $0 [service]; known: $(printf '%s ' "${services[@]%%|*}")" >&2
	exit 2
fi
pkg="cerulean-$key"
base="Cerulean.$svc"
req=AzureRequest
cfg=AzureConfig

client_dir="$script_dir/../$pkg"
core_dir="$script_dir/../cerulean-core"
spec="$script_dir/$key.json"

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT
raw_base="https://raw.githubusercontent.com/Azure/azure-rest-api-specs/$specs_commit/specification"

fetch() { # path under specification/
	mkdir -p "$work/$(dirname "$1")"
	curl -fsSL -o "$work/$1" "$raw_base/$1"
}

IFS=, read -ra spec_files <<<"$spec_file"
for f in "${spec_files[@]}"; do fetch "$f"; done
# Several spec files are merged into the first one (a name clash with different content, descriptions
# aside, is an error; the first file's version is kept).
main="$work/main.json"
(cd "$work" && jq -s 'def nodesc: walk(if type == "object" and (.description | type) == "string" then del(.description) else . end);
  reduce .[1:][] as $d (.[0]; reduce ("paths", "definitions", "parameters") as $k (.; reduce (($d[$k] // {}) | to_entries[]) as $e (.; if .[$k][$e.key] == null then .[$k][$e.key] = $e.value elif (.[$k][$e.key] | nodesc) != ($e.value | nodesc) then error("clash: \($e.key)") else . end)))' "${spec_files[@]}") >"$main"
# Relative $ref targets (common-types, sibling files), resolved against the referring
# file's directory and fetched transitively. Main files are included so cross-refs between them resolve.
ext_files=()
for f in "${spec_files[@]}"; do ext_files+=("$work/$f"); done
queue=("${spec_files[@]}")
while test "${#queue[@]}" -gt 0; do
	cur="${queue[0]}"
	queue=("${queue[@]:1}")
	while IFS= read -r r; do
		p="$(realpath -m --relative-to="$work" "$work/$(dirname "$cur")/$r")"
		if ! test -f "$work/$p"; then
			fetch "$p"
			ext_files+=("$work/$p")
			queue+=("$p")
		fi
	done < <(jq -r '[.. | objects | .["$ref"]? // empty | select(startswith("#") | not) | select(test("examples/") | not) | split("#")[0]] | unique[]' "$work/$cur")
done
ext_json="$work/ext.json"
# Refs inside imported files become local ones: everything is flattened into one document.
jq -s 'map(walk(if type == "object" and has("$ref") then .["$ref"] |= sub("^[^#]*#"; "#") else . end))' "${ext_files[@]:-/dev/null}" >"$ext_json"

# Deterministic spec preprocessing, applied before generation:
# - drop x-ms-examples (they reference ~1000 example files and are unused);
# - keep only the requested operations, the parameters they use and the definitions
#   reachable from them;
# - inline the external definitions/parameters still referenced (plus their own deps) into
#   the main spec (a name clash with different content is an error) and rewrite external
#   $refs to local ones;
# - prefix schemas named like the Logging types the generator always emits (containerapps'
#   "LogLevel"), which otherwise fail with "Conflicting exports".
jq --argjson ops "$ops" --slurpfile ext "$ext_json" '
({definitions: ([$ext[0][] | .definitions // {}] | add // {}), parameters: ([$ext[0][] | .parameters // {}] | add // {})}) as $ext_all |
  def refs($p): [.. | objects | .["$ref"]? // empty | select(startswith("#/\($p)/")) | ltrimstr("#/\($p)/")];
  def ext_refs($p): [.. | objects | .["$ref"]? // empty | select(test("^[^#]+#/\($p)/")) | sub("^[^#]*#/\($p)/"; "")] | unique;
  def closure($all; $seed): {seen: $seed, todo: $seed} | until(.todo == []; . as $s | ([$s.todo[] | $all[.] | refs("definitions")[]] | unique - $s.seen) as $new | .seen += $new | .todo = $new) | .seen;
  def merge($k; $names): . as $m | reduce $names[] as $n (.; if ($m[$k][$n] // $ext_all[$k][$n] | walk(if type == "object" and has("$ref") then .["$ref"] |= sub("^[^#]*#"; "#") else . end)) != $ext_all[$k][$n] then error("clash: \($n)") else .[$k][$n] = $ext_all[$k][$n] end);
  .info.version = "0" |
  walk(if type == "object" then del(.["x-ms-examples"]) else . end) |
  .paths |= (map_values(with_entries(select((.value | type == "object") and (.value.operationId? // "" | . as $id | any($ops[]; . as $r | $id | test($r))))))
    | with_entries(select(.value != {}))) |
  (.paths | refs("parameters") | unique) as $pk |
  .parameters |= with_entries(select(.key | IN($pk[]))) |
  (.definitions // {}) as $all |
  ((.paths | refs("definitions")) + (.parameters | refs("definitions")) | unique) as $seed |
  .definitions |= with_entries(select(.key | IN(closure($all; $seed)[]))) |
  # external definitions (or their deps) named like a different local one (storage ErrorResponse,
  # UserAssignedIdentity) are imported as Common<Name>
  def norm: walk(if type == "object" and has("$ref") then .["$ref"] |= sub("^[^#]*#"; "#") else . end);
  .definitions as $loc |
  ext_refs("parameters") as $ep |
  closure($ext_all.definitions; ext_refs("definitions") + [$ep[] | $ext_all.parameters[.] | refs("definitions")[]] | unique) as $need |
  [$need[] | select($loc[.] != null and ($loc[.] | norm) != $ext_all.definitions[.])] as $ren |
  def ren: walk(if type == "object" and has("$ref") and (.["$ref"] | startswith("#/definitions/")) and (.["$ref"] | ltrimstr("#/definitions/") | IN($ren[])) then .["$ref"] |= sub("#/definitions/"; "#/definitions/Common") else . end);
  walk(if type == "object" and has("$ref") and (.["$ref"] | test("^[^#]+#/definitions/")) and (.["$ref"] | sub("^[^#]*#/definitions/"; "") | IN($ren[])) then .["$ref"] |= sub("^[^#]*#/definitions/"; "#/definitions/Common") else . end) |
  merge("parameters"; $ep) |
  .parameters |= with_entries(if .key | IN($ep[]) then .value |= ren else . end) |
  reduce $need[] as $n (.; if $n | IN($ren[]) then .definitions["Common" + $n] = ($ext_all.definitions[$n] | ren) elif .definitions[$n] == null then .definitions[$n] = ($ext_all.definitions[$n] | ren) else . end) |
  walk(if type == "object" and has("$ref") then .["$ref"] |= sub("^[^#]*#"; "#") else . end) |
  (["LogContext", "LogLevel", "LogExec", "LogExecWithContext"]) as $clash |
  .definitions |= with_entries(if .key | IN($clash[]) then .key = "Azure" + .key else . end) |
  walk(if type == "object" and has("$ref") and (.["$ref"] | startswith("#/definitions/")) and (.["$ref"] | ltrimstr("#/definitions/") | IN($clash[])) then .["$ref"] |= sub("#/definitions/"; "#/definitions/Azure") else . end)
' "$main" >"$spec"

if ! test -f "$jar"; then
	curl -fsSL -o "$jar" \
		"https://repo1.maven.org/maven2/org/openapitools/openapi-generator-cli/$generator_version/openapi-generator-cli-$generator_version.jar"
fi

rm -rf "$client_dir"
mkdir -p "$client_dir"

java -jar "$jar" generate \
	-i "$spec" \
	-g haskell-http-client \
	-o "$work/gen" \
	--additional-properties="cabalPackage=$pkg,baseModule=$base,requestType=$req,configType=$cfg,useKatip=false,generateLenses=false,modelDeriving=G.Generic" \
	--ignore-file-override="$script_dir/.openapi-generator-ignore" >/dev/null

# Only lib/ is kept; the package is described by the package.yaml written below (hpack).
cp -r "$work/gen/lib" "$client_dir/lib"
lib="$client_dir/lib/$(tr . / <<<"$base")"
rm "$lib/LoggingKatip.hs" # useKatip=false; the import in Logging.hs is under #ifdef USE_KATIP
# Generic on the models (modelDeriving above) needs its import.
sed -i 's/^import qualified Data.Aeson as A$/&\nimport qualified GHC.Generics as G/' "$lib/Model.hs"
grep -q '^import qualified GHC.Generics as G$' "$lib/Model.hs"
# GHC >= 9.12 warns on deriving Typeable (-Wderiving-typeable), which --pedantic turns into errors.
find "$client_dir/lib" -name '*.hs' -exec sed -i -E \
	-e 's/,[[:space:]]*P\.Typeable//g' \
	-e 's/[[:space:]]*deriving \(P\.Typeable\)//g' {} +
# The generated enums ignore modelDeriving, so add Generic to them too (after the Typeable removal).
sed -i 's/^  deriving (P.Show, P.Eq, P.Ord, P.Bounded, P.Enum)$/  deriving (P.Show, P.Eq, P.Ord, P.Bounded, P.Enum, G.Generic)/' "$lib/Model.hs"

# Service-independent runtime modules (identical across services up to the module prefix, the spec
# header comment and the user agent) move to cerulean-core; compute is the designated source, every
# other service must reproduce them byte for byte.
stage="$work/core"
mkdir -p "$stage/Cerulean/Core"
mv "$lib/Core.hs" "$stage/Cerulean/Core.hs"
for m in Client Logging LoggingMonadLogger MimeTypes; do mv "$lib/$m.hs" "$stage/Cerulean/Core/$m.hs"; done
find "$stage" -name '*.hs' -exec sed -i -E \
	-e '1,/^-\}$/c\{-\n   Cerulean.Core: runtime shared by all Cerulean clients (generated by openapi-generator, haskell-http-client)\n-}' \
	-e "s#\"$pkg/0\.1\.0\.0\"#\"cerulean-core/0.1.0.0\"#" \
	-e "s#Cerulean\.$svc\.Core\b#Cerulean.Core#g" \
	-e "s#Cerulean\.$svc\.#Cerulean.Core.#g" {} +
find "$client_dir/lib" -name '*.hs' -exec sed -i -E \
	-e "s#Cerulean\.$svc\.Core\b#Cerulean.Core#g" \
	-e "s#Cerulean\.$svc\.(Client|Logging|MimeTypes)\b#Cerulean.Core.\1#g" {} +

fourmolu -q -i --config "$script_dir/../fourmolu.yaml" "$stage"

if test "$key" = compute; then
	rm -rf "$core_dir"
	mkdir -p "$core_dir"
	cp -r "$stage" "$core_dir/lib"
	cp "$script_dir"/../{LICENSE,README.md,CHANGELOG.md} "$core_dir/"
	cat >"$core_dir/package.yaml" <<-EOF
		<<: !include "../_common.yaml"
		name: cerulean-core
		synopsis: Runtime shared by the Cerulean Azure clients
		description: |
		  HTTP client runtime (request/config types, MIME types, logging) shared by the
		  cerulean-* Azure Resource Manager clients, generated by openapi-generator.
		cpp-options: -DUSE_MONAD_LOGGER
		library:
		  source-dirs: lib
	EOF
else
	diff -r "$stage" "$core_dir/lib" || {
		echo "core modules from $key differ from cerulean-core" >&2
		exit 1
	}
fi

core_version="$(sed -n 's/^version: *//p' "$script_dir/../_common.yaml")"
cp "$script_dir"/../{LICENSE,README.md,CHANGELOG.md} "$client_dir/"
cat >"$client_dir/package.yaml" <<-EOF
	<<: !include "../_common.yaml"
	name: $pkg
	synopsis: Client for the Azure $svc resource management API
	description: |
	  Generated client for the Azure $svc resource management API,
	  built on cerulean-core.
	library:
	  source-dirs: lib
	  dependencies:
	    - cerulean-core == $core_version
EOF
fourmolu -q -i "$client_dir" "$core_dir"
