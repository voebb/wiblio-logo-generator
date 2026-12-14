# frozen_string_literal: true

WiblioLogo::Engine.routes.draw do
  get "/" => "generator#index"
  get "/data" => "generator#index"
  post "/communities/:community_id/invitation" => "invitations#create",
       :defaults => {
         format: :json,
       }
  delete "/communities/:community_id/invitation" => "invitations#destroy",
         :defaults => {
           format: :json,
         }
  get "/join/:token" => "invitations#show"
end
