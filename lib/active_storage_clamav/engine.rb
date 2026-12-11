# frozen_string_literal: true

module ActiveStorageClamav
  class Engine < Rails::Engine
    initializer "active_storage_clamav.model" do
      ActiveSupport.on_load(:active_record) { extend ActiveStorageClamav::Model }
    end

    config.to_prepare { ActiveStorageClamav.install! }
  end
end
