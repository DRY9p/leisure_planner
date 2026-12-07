Rails.application.routes.draw do
  root "calendar#show"

  resource :session
  resources :passwords, param: :token

  resources :programs, except: :show
  resources :events, only: %i[new create edit update destroy]

  # Маршруты для экспорта в .ics
  get "export/day/:date", to: "exports#day", as: :export_day, defaults: { format: "ics" }, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
  get "export/events/:id", to: "exports#event", as: :export_event, defaults: { format: "ics" }

  get "up", to: "rails/health#show", as: :rails_health_check
end
