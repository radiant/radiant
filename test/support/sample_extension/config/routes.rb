Rails.application.routes.draw do
  get "/sample-extension-check", to: proc { [200, {}, ["sample extension route"]] }
end
