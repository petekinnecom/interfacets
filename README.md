# Interfacets

Rails on the server, Ruby in the browser, React for rendering.

Using WebAssembly to run [MRuby](https://mruby.org/) in the browser, Interfacets allows you to share both state and behavior seamlessly between frontend and backend. Declare the schema and behaviors of an object that you need on the frontend. Fulfill the schema on the backend. Build your React frontend from the comfort of Ruby. Let interfacets handle the rest.

## Choose your own adventure

- [Peruse some demo code](./docs/demo/README.md)
- [Read the tutorial](./docs/tutorial/0-intro.md)
- [Ponder a minimal sinatra example](https://github.com/petekinnecom/interfacets/tree/main/examples/sinatra_minimal)
- [Contemplate a minimal rails example](https://github.com/petekinnecom/interfacets/tree/main/examples/rails_app)
- Scan the technical documentation <sub>(...some day, but not ready yet. Sorry, I'll probably have AI write it so I can spend more time rollerblading)</sub>

## The fine print

Interfacets is developed using itch-driven-development: I have an itch, I scratch it.

This is an early version; expect unexpected breaking changes. Like Larry Enticer, I'm pretty much [just gonna send it](https://www.youtube.com/watch?v=RSuLFvalhnQ).

~~I wrote it all by hand. This is my little home away from Claude, at least for now.~~

UGH, FINE, I'M USING AI NOW.

It wasn't made with ❤️, it was made with 💥 and `¯\_(ツ)_/¯`

## Development

`bin/test` runs every suite.

The mruby wasm artifacts are built in Docker (required) from
`gem/lib/interfacets/mruby/build.dockerfile`. To rebuild them, run:

```
bin/build-wasm
```

It installs three files:

- `frontend/src/ruby.js`: the browser build (single file, wasm embedded)
- `gem/test/wasm/test.wasm`: the node side module used by the wasm tests
- `gem/test/wasm/test.mjs`: the node glue code (emscripten's `test.js`) for the above

## License

[WTFPL](https://www.wtfpl.net/txt/copying/)
