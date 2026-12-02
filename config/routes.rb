# frozen_string_literal: true

WiblioLogo::Engine.routes.draw do
  get "/" => "generator#index"
  get "/data" => "generator#index"
end
