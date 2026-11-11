# frozen_string_literal: true

require("test_helper")

class TemplateTest < InterfacetsTest
  class MockBuilder
    attr_reader(:nodes)
    def initialize
      @nodes = []
    end

    def capture
      raise(ArgumentError) unless block_given?
      original_nodes = @nodes
      @nodes = []
      yield
      captured_nodes = @nodes
      @nodes = original_nodes
      captured_nodes
    end

    def apply(nodes)
      @nodes.concat(nodes)
    end

    def add_node(node)
      @nodes << node
    end

    def div(attrs = {}, &)
      node = { type: :div, attrs: attrs, children: [] }
      if block_given?
        original_nodes = @nodes
        @nodes = node[:children]
        yield
        @nodes = original_nodes
      end
      @nodes << node
      node
    end

    def p(text)
      @nodes << { type: :p, text: text }
    end

    def render(template_class, **props, &)
      template_class.render(nil, self, **props, &)
    end
  end

  class CardTemplate < Interfacets::Client::Template
    slot(:header)
    slot(:footer)

    def call(c, slots:, title:, padded: true)
      c.div(class: "card") do
        if slots.has?(:header)
          c.div(class: "card-header") do
            slots.render(:header, title)
          end
        end

        body_class = padded ? "card-body padded" : "card-body"
        if slots.has?(:main)
          c.div(class: body_class) do
            slots.render(:main)
          end
        end
        if slots.has?(:footer)
          c.div(class: "card-footer") do
            slots.render(:footer)
          end
        end
      end
    end
  end

  def test_template__implicit_main
    c = MockBuilder.new
    c.render(
      CardTemplate,
      title: "Simple Card"
    ) do
      c.p("This is just normal content.")
    end

    expected = [
      {
        type: :div,
        attrs: { class: "card" },
        children: [
          {
            type: :div,
            attrs: { class: "card-body padded" },
            children: [
              { type: :p, text: "This is just normal content." }
            ]
          }
        ]
      }
    ]
    assert_equal(expected, c.nodes)
  end

  def test_template__named_slots
    c = MockBuilder.new
    c.render(
      CardTemplate,
      title: "Advanced Card"
    ) do |s|
      s.header do |title_arg|
        c.p("Header: #{title_arg}")
      end
      c.p("Main content")
      s.footer do
        c.p("Footer content")
      end
    end

    expected = [
      {
        type: :div,
        attrs: { class: "card" },
        children: [
          {
            type: :div,
            attrs: { class: "card-header" },
            children: [
              { type: :p, text: "Header: Advanced Card" }
            ]
          },
          {
            type: :div,
            attrs: { class: "card-body padded" },
            children: [
              { type: :p, text: "Main content" }
            ]
          },
          {
            type: :div,
            attrs: { class: "card-footer" },
            children: [
              { type: :p, text: "Footer content" }
            ]
          }
        ]
      }
    ]
    assert_equal(expected, c.nodes)
  end

  def test_template__no_block
    c = MockBuilder.new
    c.render(
      CardTemplate,
      title: "No Block Card"
    )

    expected = [
      {
        type: :div,
        attrs: { class: "card" },
        children: []
      }
    ]
    assert_equal(expected, c.nodes)
  end

  def test_template__named_slots_only_does_not_have_main
    c = MockBuilder.new
    c.render(
      CardTemplate,
      title: "Header Only"
    ) do |s|
      s.header do |title_arg|
        c.p("Header: #{title_arg}")
      end
    end

    expected = [
      {
        type: :div,
        attrs: { class: "card" },
        children: [
          {
            type: :div,
            attrs: { class: "card-header" },
            children: [
              { type: :p, text: "Header: Header Only" }
            ]
          }
        ]
      }
    ]
    assert_equal(expected, c.nodes)
  end

  def test_slots__has_main_logic
    slots_empty = Interfacets::Client::Slots.new(
      c: nil,
      slots_hash: {},
      declared: [],

      main_nodes: []
    )
    refute(slots_empty.has?(:main))

    slots_nil = Interfacets::Client::Slots.new(
      c: nil,
      slots_hash: {},
      declared: [],

      main_nodes: nil
    )
    refute(slots_nil.has?(:main))

    slots_present = Interfacets::Client::Slots.new(
      c: nil,
      slots_hash: {},
      declared: [],

      main_nodes: [{ type: :p }]
    )
    assert(slots_present.has?(:main))

    slots_explicit = Interfacets::Client::Slots.new(
      c: nil,
      slots_hash: { main: -> {
      } },
      declared: [],
      main_nodes: []
    )
    assert(slots_explicit.has?(:main))
  end

  def test_slot__reserved_names
    %i[render capture slots evaluator call].each do |reserved_name|
      err = assert_raises(ArgumentError) {
        Class.new(Interfacets::Client::Template) do
          slot(reserved_name)
        end
      }
      assert_equal(
        "Slot name :#{reserved_name} is reserved",
        err.message
      )
    end

    # Valid slot should not raise, including :main and custom slots
    klass = Class.new(Interfacets::Client::Template) do
      slot(:main)
      slot(:sidebar)
    end
    assert(klass.method_defined?(:main))
    assert(
      klass.method_defined?(:sidebar)
    )
  end
end
