// Keep the distributed engine small while preserving Godot's streaming loader.
const networkFetch = window.fetch.bind(window);
window.fetch = async (resource, options) => {
  const url = new URL(resource instanceof Request ? resource.url : resource, document.baseURI);
  if (url.href !== new URL('index.wasm', document.baseURI).href) return networkFetch(resource, options);
  const packed = await networkFetch('engine.bin', options);
  if (!packed.ok) throw new Error('引擎下载失败，请刷新网页');
  return new Response(packed.body.pipeThrough(new DecompressionStream('gzip')), {
    headers: {'Content-Type': 'application/wasm', 'Content-Length': '39514754'}
  });
};
