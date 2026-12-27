{
  lib,
  stdenvNoCC,
  fetchFromGitHub,
  fetchPnpmDeps,
  pnpmConfigHook,
  pnpm_12,
  nodejs,
  makeWrapper,
  ...
}:
stdenvNoCC.mkDerivation (finalAttrs: {
  pname = "penpot-mcp";
  version = "2.20.0";
  __structuredAttrs = true;
  strictDeps = true;

  src = fetchFromGitHub {
    owner = "penpot";
    repo = "penpot";
    tag = finalAttrs.version;
    rootDir = "mcp";
    hash = "sha256-cBHNsFyeEL53YVWd5QNjDsQ8hAPjYfB52BfrIRRMMwQ=";
  };

  postPatch = ''
    sed -i '/storeDir:/d' pnpm-workspace.yaml
  '';

  nativeBuildInputs = [
    nodejs
    pnpm_12
    pnpmConfigHook
    makeWrapper
  ];

  pnpmDeps = fetchPnpmDeps {
    inherit (finalAttrs) pname version src;
    pnpm = pnpm_12;
    fetcherVersion = 4;
    prePnpmInstall = "sed -i '/storeDir:/d' pnpm-workspace.yaml";
    hash = "sha256-+zWM6cyuSXVzNHb/ITP+VJHuEBSAwBQO+1GukN9a6Ro=";
  };

  outputs = ["out" "plugin"];

  buildPhase = ''
    runHook preBuild
    pnpm run build
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall

    rm -rf node_modules packages/*/node_modules
    pnpm install --offline --prod --ignore-scripts --frozen-lockfile

    rm -f node_modules/.pnpm/node_modules/mcp-common node_modules/.pnpm/node_modules/mcp-plugin \
      node_modules/.pnpm/node_modules/mcp-browser-extension

    mkdir -p "$out/lib/penpot-mcp/packages/server"
    cp -r node_modules "$out/lib/penpot-mcp/node_modules"
    cp -r packages/server/dist packages/server/data packages/server/node_modules packages/server/package.json \
      "$out/lib/penpot-mcp/packages/server/"

    mkdir -p "$plugin"
    cp -r packages/plugin/dist/. "$plugin/"

    cp '${./serve-plugin.mjs}' "$out/lib/penpot-mcp/serve-plugin.mjs"

    # The plugin server is preloaded with --import rather than from a launcher
    # script, because the server entry point only calls main() when argv[1] ends
    # in "index.js"; it must stay the script argument.
    makeWrapper '${lib.getExe nodejs}' "$out/bin/penpot-mcp" \
      --chdir "$out/lib/penpot-mcp/packages/server" \
      --add-flags "--import file://$out/lib/penpot-mcp/serve-plugin.mjs" \
      --add-flags "$out/lib/penpot-mcp/packages/server/dist/index.js" \
      --set-default PENPOT_MCP_PLUGIN_ROOT "$plugin" \
      --set-default PENPOT_MCP_PLUGIN_SERVER_PORT 4400

    runHook postInstall
  '';

  meta = {
    description = "Official Penpot MCP server, exposing Penpot design-file operations to LLMs, and the web server providing its Penpot plugin";
    homepage = "https://github.com/penpot/penpot/tree/${finalAttrs.version}/mcp";
    license = lib.licenses.mpl20;
    maintainers = with lib.maintainers; [ners];
    mainProgram = "penpot-mcp";
    platforms = lib.platforms.all;
  };
})
