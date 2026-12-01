// wrangler は .wasm の import を WebAssembly.Module として渡す (CompiledWasm の既定の規則)。
declare module "*.wasm" {
  const module: WebAssembly.Module;
  export default module;
}
