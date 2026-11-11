# frozen_string_literal: true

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
        },
      )
  )
end

