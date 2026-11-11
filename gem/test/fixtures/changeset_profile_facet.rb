# frozen_string_literal: true

module Interfacets
  module Test
    ProfileRecord = Struct.new(
      :id,
      :name,
      :email,
      :tags,
      :address,
      :phones
    )
    ProfileAddressRecord = Struct.new(:city, :zip) # rubocop:disable Lint/StructNewOverride
    ProfilePhoneRecord = Struct.new(:id, :kind, :number)

    # A facet whose view surfaces changeset state as text so tests can assert
    # on it, and whose buttons mutate the entity, its reference and its
    # collection through the public entity API.
    module ChangesetProfileFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |user|
        render_to(:dom) do |c|
          c.div(
            "#{user.name}|#{user.email}",
            id: "values"
          )
          c.div(
            user.changed?.to_s,
            id: "changed"
          )
          c.div(
            user.changed?(:name).to_s,
            id: "changed-name"
          )
          c.div(
            user.changed?(:email).to_s,
            id: "changed-email"
          )
          c.div(
            user.changed?(:address).to_s,
            id: "changed-address"
          )
          c.div(
            user.changed?(:phones).to_s,
            id: "changed-phones"
          )
          c.div(
            user.changed?(:nope).to_s,
            id: "changed-unknown"
          )
          c.div(

            user
              .changeset
              .any?
              .to_s,

            id: "cs-any"

          )
          c.div(

            user
              .changeset
              .empty?
              .to_s,

            id: "cs-empty"

          )
          c.div(

            user
              .changeset
              .changed?(:name)
              .to_s,

            id: "cs-changed-name"

          )
          c.div(

            user
              .changeset
              .original(:name)
              .inspect,

            id: "orig-name"

          )
          c.div(

            user
              .changeset
              .server_value(:email)
              .inspect,

            id: "server-email"

          )
          c.div(

            user
              .changeset
              .original(:tags)
              .inspect,

            id: "orig-tags"

          )
          c.div(

            user
              .changeset
              .attributes
              .map(&:to_s)
              .sort
              .join(","),

            id: "attrs"

          )
          c.div(

            user
              .changeset
              .attributes
              .include?(:name)
              .to_s,

            id: "attrs-incl-sym"

          )
          c.div(

            user
              .changeset
              .attributes
              .include?("name")
              .to_s,

            id: "attrs-incl-str"

          )
          c.div(

            user
              .changeset
              .attributes
              .include?(nil)
              .to_s,

            id: "attrs-incl-nil"

          )

          diff = user.changeset.diff
          c.div(

            diff
              .keys
              .sort
              .join(","),

            id: "diff-keys"

          )
          c.div(
            diff.key?(:name).to_s,
            id: "diff-key-sym"
          )
          c.div(
            diff.key?("name").to_s,
            id: "diff-key-str"
          )
          c.div(
            diff.has_key?(:email).to_s,
            id: "diff-has-key"
          )
          if diff[:name]
            c.div(
              "#{diff[:name][:from]}>#{diff["name"]["to"]}",
              id: "diff-name-keys"
            )
            c.div(
              "#{diff[:name][0]}>#{diff[:name][1]}",
              id: "diff-name-idx"
            )
            from, to = diff[:name]
            c.div(
              "#{from}>#{to}",
              id: "diff-name-destructure"
            )
            c.div(

              (diff[:name] == [user.changeset.original(:name), user.name]).to_s,
              id: "diff-name-eq-array"

            )
          end
          c.div(
            diff[:tags].to_a.inspect,
            id: "diff-tags"
          ) if diff[:tags]
          c.div(
            diff["nothing"].inspect,
            id: "diff-missing"
          )

          if user.address
            c.div(
              "#{user.address.city}|#{user.address.zip}",
              id: "addr-values"
            )
            c.div(

              user
                .address
                .changed?
                .to_s,

              id: "addr-changed"

            )
            c.div(

              user
                .address
                .changed?(:city)
                .to_s,

              id: "addr-changed-city"

            )
            c.div(

              user
                .address
                .changed?(:zip)
                .to_s,

              id: "addr-changed-zip"

            )
          else
            c.div("none", id: "addr-values")
          end
          orig_addr = user.changeset.original(:address)
          c.div(
            (orig_addr ? orig_addr.city : nil).inspect,
            id: "orig-addr-city"
          )

          cs = user.phones.changeset
          c.div(

            user
              .phones
              .map { "#{_1.kind}:#{_1.number}" }
              .join(","),

            id: "phones"

          )
          c.div(

            user
              .phones
              .changed?
              .to_s,

            id: "phones-changed"

          )
          c.div(

            cs
              .added
              .map(&:number)
              .inspect,

            id: "phones-added"

          )
          c.div(

            cs
              .removed
              .map(&:number)
              .inspect,

            id: "phones-removed"

          )
          c.div(

            cs
              .modified
              .map(&:number)
              .inspect,

            id: "phones-modified"

          )
          c.div(
            cs.order_changed?.to_s,
            id: "phones-order-changed"
          )
          c.div(cs.any?.to_s, id: "phones-any")
          c.div(
            cs.changed?.to_s,
            id: "phones-cs-changed"
          )
          c.div(
            cs.empty?.to_s,
            id: "phones-empty"
          )
          c.div(

            user
              .changeset
              .original(:phones)
              .map(&:number)
              .inspect,

            id: "orig-phones"

          )

          c.button(
            "Rename",
            onClick: -> { user.name = "Renamed" }
          )
          c.button(
            "Rename Back",
            onClick: -> { user.name = user.changeset.original(:name) }
          )
          c.button(
            "Change Email",
            onClick: -> { user.email = "new@example.com" }
          )
          c.button(
            "Change Tags",
            onClick: -> { user.tags = user.tags + ["c"] }
          )
          c.button(
            "Mutate Tags In Place",
            onClick: -> { user.tags << "z" }
          )
          c.button(
            "Revert Name Changeset",
            onClick: -> { user.changeset.revert!(:name) }
          )
          c.button(
            "Revert All Changeset",
            onClick: -> { user.changeset.revert! }
          )
          c.button(
            "Revert Name Entity",
            onClick: -> { user.revert!(:name) }
          )
          c.button(
            "Revert All Entity",
            onClick: -> { user.revert! }
          )
          c.button(
            "Revert Unknown",
            onClick: -> { user.changeset.revert!(:nope) }
          )
          c.button(
            "Checkpoint",
            onClick: -> { user.checkpoint! }
          )
          c.button(
            "Save",
            onClick: -> { user.save }
          )

          c.button(
            "Edit City",
            onClick: -> { user.address.city = "Paris" }
          )
          c.button(
            "Edit Zip",
            onClick: -> { user.address.zip = "75001" }
          )
          c.button(

            "Revert Address",

            onClick: -> {
              user
                .address
                .changeset
                .revert!
            }

          )
          c.button(

            "Revert City",

            onClick: -> {
              user
                .address
                .changeset
                .revert!(:city)
            }

          )
          c.button(
            "Revert Address From Parent",
            onClick: -> { user.changeset.revert!(:address) }
          )
          c.button(
            "Clear Address",
            onClick: -> { user.address = nil }
          )
          c.button(

            "Build Address",

            onClick: -> {
              user.association(:address).build(city: "Built", zip: "0")
            }

          )

          c.button(

            "Edit First Phone",

            onClick: -> {
              user
                .phones
                .first
                .number = "edited"
            }

          )
          c.button(

            "Edit Last Phone",

            onClick: -> {
              user
                .phones
                .last
                .number = "edited-last"
            }

          )
          c.button(

            "Add Phone",

            onClick: -> {
              user.phones.build(
                id: nil,
                kind: "new",
                number: "999"
              )
            }

          )
          c.button(
            "Remove First Phone",
            onClick: -> { user.phones.delete(user.phones.first) }
          )
          c.button(
            "Remove Last Phone",
            onClick: -> { user.phones.pop }
          )
          c.button(

            "Reverse Phones",

            onClick: -> {
              user.phones.replace(

                user
                  .phones
                  .reverse
                  .to_a

              )
            }

          )
          c.button(
            "Rotate Phones",
            onClick: -> { user.phones.push(user.phones.shift) }
          )
          c.button(
            "Revert Phones",
            onClick: -> { user.phones.revert! }
          )
          c.button(

            "Revert Phones Changeset",

            onClick: -> {
              user
                .phones
                .changeset
                .revert!
            }

          )
          c.button(
            "Revert Phones From Parent",
            onClick: -> { user.changeset.revert!(:phones) }
          )
        end
      end

      entity_base do
        accessor(:id)
        accessor(:name)
        accessor(:email)
        accessor(:tags)

        reference(:address) do
          accessor(:city)
          accessor(:zip)
        end

        collection(:phones) do
          accessor(:id)
          accessor(:kind)
          accessor(:number)
        end

        server_action(:save)
      end

      server_entity do
        find do |id, **|
          build(
            self,
            ChangesetProfileFacet.db.fetch(id)
          )
        end

        def save
        end
      end
    end
  end
end
