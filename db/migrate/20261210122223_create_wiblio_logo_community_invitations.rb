# frozen_string_literal: true

class CreateWiblioLogoCommunityInvitations < ActiveRecord::Migration[8.1]
  def change
    create_table :wiblio_logo_community_invitations do |t|
      t.integer :group_id, null: false
      t.integer :invite_id
      t.integer :created_by_id
      t.integer :updated_by_id
      t.string :token_digest, null: false
      t.text :encrypted_token, null: false
      t.boolean :enabled, null: false, default: true
      t.timestamps
    end

    add_index :wiblio_logo_community_invitations, :group_id, unique: true
    add_index :wiblio_logo_community_invitations, :invite_id
    add_index :wiblio_logo_community_invitations, :created_by_id
    add_index :wiblio_logo_community_invitations, :updated_by_id
    add_index :wiblio_logo_community_invitations, :token_digest, unique: true
    add_foreign_key :wiblio_logo_community_invitations, :groups, on_delete: :cascade
    add_foreign_key :wiblio_logo_community_invitations, :invites, on_delete: :nullify
    add_foreign_key :wiblio_logo_community_invitations,
                    :users,
                    column: :created_by_id,
                    on_delete: :nullify
    add_foreign_key :wiblio_logo_community_invitations,
                    :users,
                    column: :updated_by_id,
                    on_delete: :nullify
  end
end
