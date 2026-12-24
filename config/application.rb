require_relative "boot"

require "rails/all"

Bundler.require(*Rails.groups)

module SupportAgent
  class Application < Rails::Application
    config.load_defaults 8.1

    config.autoload_lib(ignore: %w[assets tasks])

    # Keep AI, knowledge, and data-tool code in app/services
    config.autoload_paths << Rails.root.join("app/services")

    # Security: default time zone UTC
    config.time_zone = "UTC"
  end
end
