# frozen_string_literal: true

RSpec.describe WiblioLogo::GeneratorController do
  fab!(:user)

  describe "#index" do
    it "requires authentication" do
      get "/wiblio-logo/data.json"

      expect(response.status).to eq(403)
    end

    it "returns a demo QR and default palettes without creating an invitation" do
      sign_in(user)

      expect { get "/wiblio-logo/data.json" }.not_to change(Invite, :count)

      expect(response.status).to eq(200)
      body = response.parsed_body
      expect(body["can_use_wiblio_logo"]).to eq(false)
      expect(body["qr_modules"]).to eq(RQRCode::QRCode.new(body["demo_url"]).modules)
      expect(body["palettes"]["light"]["tertiary"]).to eq("#3cd6db")
      expect(body["palettes"]["dark"]["secondary"]).to eq("#2c2c2c")
    end

    it "allows the Wiblio workshop for administrators" do
      sign_in(Fabricate(:admin))

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["can_use_wiblio_logo"]).to eq(true)
    end

    it "keeps the Wiblio workshop hidden for moderators" do
      sign_in(Fabricate(:moderator))

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["can_use_wiblio_logo"]).to eq(false)
    end

    it "uses installed Wiblio palettes rather than a neutral palette" do
      scheme = Fabricate(:color_scheme, name: "Wiblio Default", color_scheme_colors: [])
      scheme.color_scheme_colors.create!(name: "tertiary", hex: "12abcd")
      dark = Fabricate(:color_scheme, name: "Wiblio Dark", color_scheme_colors: [])
      dark.color_scheme_colors.create!(name: "primary", hex: "dedede")
      sign_in(user)

      get "/wiblio-logo/data.json"

      expect(response.status).to eq(200)
      expect(response.parsed_body["palettes"]["light"]["tertiary"]).to eq("#12abcd")
      expect(response.parsed_body["palettes"]["dark"]["primary"]).to eq("#dedede")
    end
  end
end
