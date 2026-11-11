# frozen_string_literal: true

module Interfacets
  module Shared
    class Entity
      include(Shared::Validations)
      include(EntityDsl)

      class << self
        # An entity's baseline is checkpointed as soon as it is built.
        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def new(*args, **opts, &block)
          super(*args, **opts, &block).tap(&:checkpoint!)
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding

        def inherited(subclass) # rubocop:disable Lint/MissingSuper
          subclass.inherit_attributes(self)

          # The page load is a request too (the browser's GET): reply-only, so no
          # role may send it, but its reply runs the `after(:hydrate)` hooks.
          subclass.action(
            :hydrate,
            accepted_by: [],
            reply_accepted_by: :client
          )
          subclass.action(
            :patch,
            accepted_by: Entities::Specs::ANY,
            patch: true
          )

          subclass.accessor(
            :internal_entity_id,
            getter: -> {
              if store.respond_to?(:internal_entity_id)
                store.internal_entity_id
              else
                (@interfacets_id ||= SecureRandom.uuid)
              end
            },
            setter: ->(val) {
              if store.respond_to?(:internal_entity_id=)
                store.internal_entity_id = val
              else
                @interfacets_id = val
              end
            },
          )
        end
      end

      attr_reader(:store, :parent, :nesting)
      def initialize(store:, nesting:, parent:)
        @store = store
        @parent = parent
        @nesting = nesting
      end

      def changeset
        @changeset ||= Entities::Changeset.for(self)
      end

      def changed?(name = nil)
        changeset.changed?(name)
      end

      def checkpoint!
        if @changeset
          @changeset.checkpoint!
        else
          changeset
        end
        self
      end

      def revert!(name = nil)
        if name.nil?
          changeset.revert!
          errors.clear if respond_to?(:errors)
          untouched! if respond_to?(:untouched!)
          reset_submission! if respond_to?(:reset_submission!)
        else
          changeset.revert!(name)
          untouched!(name) if respond_to?(:untouched!)
          errors.delete(name) if respond_to?(:errors)
        end
        self
      end

      def record
        store
      end

      def ==(other)
        store == if other.is_a?(Entity)
                   other.store
        else
          other
                 end
      end

      def entity_role
        if parent.nil?
          self.class.entity_role
        else
          parent.entity_role
        end
      end

      def root
        parent ? parent.root : self
      end

      # Called on a freshly built entity (`collection.build` / `reference.build`),
      # before the attributes passed to `build` are applied. Override it in a
      # `client_entity` to assign initial values.
      def on_build; end

      def invalidate!
        if respond_to?(:on_invalidate)
          on_invalidate
        elsif store.respond_to?(:reload)
          store.reload
        end
        @association_handlers = nil
      end

      def entity_nesting
        @entity_nesting ||= (
          parent ? parent.entity_nesting + [[nesting, internal_entity_id]] : ["root"]
        )
      end

      def entity_at(nesting)
        # ignore first entry, cause it's self
        real_nesting = nesting ? nesting[1..-1] : nil

        if real_nesting.nil? || real_nesting.count == 0
          self
        else
          assoc, id_or_internal_id = real_nesting[0]
          assoc_handler = association(assoc)

          target = (
            if assoc_handler.collection?
              identifier = (
                assoc_handler.spec.respond_to?(:identifier) ? assoc_handler.spec.identifier : :id
              )
              target_id_str = id_or_internal_id.to_s
              return nil if target_id_str.empty?

              assoc_handler.get.find do |item|
                item.internal_entity_id.to_s == target_id_str || begin
                  domain_id = (
                    if item.respond_to?(identifier)
                      item.send(identifier)
else
  (item.respond_to?(:id) ? item.id : nil)
end
                  )
                  !domain_id.nil? && !domain_id.to_s.empty? && domain_id.to_s == target_id_str
                end
              end
                   else
                     assoc_handler.get
                   end
          )

          if target && real_nesting.count > 1
            target.entity_at(nesting[1..-1])
          else
            target
          end
        end
      end

      def association(name)
        # inlined to avoid polluting API
        @association_handlers ||= (
          self
            .class
            .associations
            .map { |name, spec| [name, spec.handler(self) ] }
            .to_h
        )

        @association_handlers.fetch(name.to_s)
      end
    end
  end
end
