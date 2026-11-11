# frozen_string_literal: true

original_verbose = $VERBOSE
$VERBOSE = nil

TOP_LEVEL_BINDING = self.binding
DEFAULT_LOG_LEVEL = ENV.fetch("DEFAULT_LOG_LEVEL", "debug").to_sym

class InterfacetsLogger
  class << self
    def main
      @main ||= new(level: DEFAULT_LOG_LEVEL)
    end
  end

  LEVELS = {
    debug: 0,
    info: 1,
    warn: 2,
    error: 3,
    fatal: 4
  }

  attr_accessor(:level)
  def initialize(level: :info)
    @level = LEVELS[level] || LEVELS[:info]
  end

  LEVELS.each do |method_name, level_value|
    define_method(method_name) do |message|
      puts(
        "#{method_name.to_s.upcase}: #{message}"
      ) if level_value >= level
    end
  end
end

$VERBOSE = original_verbose

module Interfacets
  module Client
    module Assets
      class << self
        attr_reader(:loader)

        def logger
          $asset_logger ||= InterfacetsLogger.main
        end

        def bootstrap(assets)
          @loader = Loader.new(assets)
          Assets.logger.debug("bootstrapping")

          assets
            .fetch("scaffolding")
            .reject { _1.match(/SecureRandom/) } #total hack, bake this into image
            .join("\n")
            .then { TOP_LEVEL_BINDING.eval(_1) }

          @loader.done_bootstrapping!
          Assets.logger.debug("done bootstrapping")

          assets.fetch("fs_map").each_key do |path|
            Assets.logger.debug("planned load: #{path}")
            @loader.load_path(path)
          end

          @loader.replay_all_inherited_hooks
        end
      end

      class Loader
        attr_reader(
          :assets,
          :loaded_classes,
          :loaded_paths,
          :bootstrapping
        )
        def initialize(assets)
          @assets = assets
          @loaded_classes = {}
          @loaded_paths = {}
          @bootstrapping = true
        end

        def done_bootstrapping!
          @bootstrapping = false
        end

        def bootstrapping?
          @bootstrapping
        end

        def path_loaded?(path)
          loaded_paths.key?(path)
        end

        def load_path(path)
          return if path_loaded?(path)

          loaded_paths[path] = true

          Assets.logger.debug("loading: #{path}")

          TOP_LEVEL_BINDING.eval(fs_map.fetch(path), path)
          Assets.logger.debug("done loading: #{path}")
        end

        def loaded?(klass)
          loaded_classes.key?(klass)
        end

        def load(klass)
          return if bootstrapping?
          return if loaded?(klass)

          loaded_classes[klass] = true

          return if klass.name.nil?

          return unless const_map.key?(klass.name)

          const_map
            .fetch(klass.name)
            .each {
              Assets.logger.debug("klass caused load: #{_1}")
              load_path(_1)
            }
        end

        def replay_all_inherited_hooks
          classes = []

          Object.constants.each do |const_name|
            begin
              const = Object.const_get(const_name)
              classes << const if const.is_a?(Class)
            rescue NameError
              nil
            end
          end

          const_map.each_key do |klass_name|
            begin
              const = Object.const_get(klass_name)
              classes << const if const.is_a?(Class)
            rescue NameError
              nil
            end
          end

          # Every file is loaded by now. Marking the classes loaded stops
          # AutoloadHook#inherited from re-dispatching (and so running the
          # hook a second time) when it sees a class it has not loaded yet.
          classes.uniq!
          classes.each { loaded_classes[_1] = true }

          # MRI runs `inherited` once per direct subclass, parents first.
          classes.sort_by { _1.ancestors.size }.each { _1.superclass&.send(:inherited, _1) }
        end

        private

        def fs_map
          @fs_map ||= assets.fetch("fs_map")
        end

        def const_map
          @const_map ||= assets.fetch("const_map")
        end
      end

      module AutoloadHook
        def extend_object(o)
          if Assets.loader.nil? || Assets.loader.bootstrapping? || Assets.loader.loaded?(self)
            super
          else
            Assets.loader.load(self)
            send(:extend_object, o)
          end
        end

        def inherited(mod)
          if Assets.loader.nil? || Assets.loader.bootstrapping? || Assets.loader.loaded?(self)
            super
          else
            Assets.loader.load(self)
            send(:inherited, mod)
          end
        end

        def append_features(mod)
          if Assets.loader.nil? || Assets.loader.bootstrapping? || Assets.loader.loaded?(self)
            super
          else
            Assets.loader.load(self)
            send(:append_features, mod)
          end
        end

        def const_missing(const_name)
          if Assets.loader.nil? || Assets.loader.bootstrapping? || Assets.loader.loaded?(self)
            super
          else
            Assets.loader.load(self)
            const_get(const_name)
          end
        end

        # rubocop:disable Style/ArgumentsForwarding, Naming/BlockForwarding
        def method_missing(meth, *args, **opts, &block)
          if Assets.loader.nil? || Assets.loader.bootstrapping? || Assets.loader.loaded?(self)
            super
          else
            Assets.loader.load(self)
            send(meth, *args, **opts, &block)
          end
        end
        # rubocop:enable Style/ArgumentsForwarding, Naming/BlockForwarding
      end
    end
  end
end
