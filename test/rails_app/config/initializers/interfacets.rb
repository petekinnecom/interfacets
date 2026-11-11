# frozen_string_literal: true

# config/initializers/interfacets.rb

Rails.configuration.to_prepare do
  Rails
    .configuration
    .x
    .interfacets
    .bus = (
    Interfacets::Server::Bus
      .new(
        root_url: "/ui",
        asset_paths: [
          Rails.root.join("app/interfacets"),
        ],
      )
  )

  Rails
    .configuration
    .x
    .interfacets
    .router = (
    Interfacets::Server::BasicRouter
      .new(
        bus: (
          Rails
            .configuration
            .x
            .interfacets
            .bus
        ),
        paths: {
          "/users/index" => "Facets::Users::Index",
          "/users" => "Facets::Users::Show",
          "/validations" => "Facets::Validations::FormFacet",
          "/nav/items" => "Facets::Navigation::ItemsIndexFacet",
          "/nav/item" => "Facets::Navigation::ItemShowFacet",
          "/mounts" => "Facets::Mounts::DashboardFacet",
          "/templates" => "Facets::Templates::PageFacet",
          "/channels" => "Facets::Channels::LiveFacet",
          "/wasm_lab/loading" => "Facets::WasmLab::LoadingFacet",
          "/wasm_lab/stdlib" => "Facets::WasmLab::StdlibFacet",
          "/wasm_lab/errors" => "Facets::WasmLab::ErrorsFacet",
          "/wasm_lab/url" => "Facets::WasmLab::UrlFacet",
          "/wasm_lab/audio" => "Facets::WasmLab::AudioFacet",
        },
      )
  )
end


