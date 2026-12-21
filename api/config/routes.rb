Rails.application.routes.draw do
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  namespace :api do
    get "me", to: "me#show"
    resources :articles, only: %i[index show create update destroy] do
      # ログインした会員の、この記事へのブックマーク(会員1人につき1つなので、単数形の resource)。
      # /api/articles/:article_id/bookmark → Api::BookmarksController の show、create、destroy
      resource :bookmark, only: %i[show create destroy]
    end
    # ログインした会員がブックマークした記事の一覧。/api/bookmarks → Api::BookmarksController の index
    resources :bookmarks, only: %i[index]
  end

  # Defines the root path route ("/")
  # root "posts#index"
end
