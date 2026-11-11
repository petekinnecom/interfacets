# frozen_string_literal: true

require_relative("../test_helper")
require_relative("support/bus_assertions")
require(
  "fixtures/association_polymorphic_facets"
)

module Interfacets
  # Inventory C5/C6: polymorphic mounts (which facet an item uses is inferred
  # from the polymorphic key (default `type`) on the server value) and association spec validation
  # errors.
  class FacetAssociationPolymorphicTest < InterfacetsTest
    include(BusAssertions)

    AP = Test::AssociationPolymorphic
    TypedText = AP::TypedText
    TypedImage = AP::TypedImage
    PlainTypeText = AP::PlainTypeText
    PlainTypeImage = AP::PlainTypeImage
    AttrText = AP::AttrText
    AttrImage = AP::AttrImage
    Page = AP::Page

    def visit(facet, record)
      AP.record = record
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/pages" => facet }
      )
      @ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      @ui.visit("/pages/1")
      @ui
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def rendered
      @ui
        .dom
        .all("p")
        .map(&:content)
    end

    def test_polymorphic_type__is_inferred_from_the_underscore_type_attribute
      record = Page.new(

        1,
        [TypedText.new("t", "hello", "text"), TypedImage.new("i", "a.png", "image")]

      )
      visit(AP::TypedPage, record)

      assert_equal(
        ["text:hello", "image:a.png"],
        rendered
      )
    end

    def test_polymorphic_type__is_inferred_from_the_type_attribute
      record = Page.new(

        1,
        [PlainTypeImage.new("i", "a.png", "image"), PlainTypeText.new("t", "hello", "text")]

      )
      visit(AP::PlainTypePage, record)

      assert_equal(
        ["image:a.png", "text:hello"],
        rendered
      )
    end

    def test_polymorphic_type__is_inferred_from_the_polymorphic_key_in_attributes
      record = Page.new(

        1,
        [AttrText.new("t", "hello", "text"), AttrImage.new("i", "a.png", "image")]

      )
      visit(AP::HashKeyPage, record)

      assert_equal(
        ["text:hello", "image:a.png"],
        rendered
      )
    end

    def test_polymorphic_items__each_use_their_own_facet_entity
      record = Page.new(

        1,
        [TypedText.new("t", "hello", "text"), TypedImage.new("i", "a.png", "image")]

      )
      visit(AP::TypedPage, record)

      click("Edit t")
      click("Edit i")

      assert_equal(
        ["text:hello!", "image:a.png?v2"],
        rendered
      )
    end

    def test_polymorphic_items__edits_are_saved_to_the_matching_server_values
      text = TypedText.new("t", "hello", "text")
      image = TypedImage.new("i", "a.png", "image")
      record = Page.new(1, [text, image])
      visit(AP::TypedPage, record)

      click("Edit t")
      click("Edit i")
      click("Save")

      assert_equal([text, image], record.blocks)
      assert_equal("hello!", text.content)
      assert_equal("a.png?v2", image.url)
      assert_equal(
        ["text:hello!", "image:a.png?v2"],
        rendered
      )
    end

    def test_polymorphic_type__unknown_raises_an_error_naming_the_type_and_known_types
      record = Page.new(

        1,
        [TypedText.new("t", "hello", "text"), TypedText.new("u", "mystery", "video")]

      )
      message = 'Unknown polymorphic type "video" for association \'blocks\' ' \
                "(known types: text, image)"

      # Raised while serializing on the server, so it is a plain ArgumentError in both runner modes.
      error = assert_raises(ArgumentError) { visit(AP::TypedPage, record) }
      assert_equal(message, error.message)
    end
  end
end
