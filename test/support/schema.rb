# frozen_string_literal: true

require "active_record"

ActiveRecord::Schema.define do
  create_table :users do |t|
    t.string :name, null: false, index: {unique: true}
    t.timestamps
  end

  create_table :posts do |t|
    t.string :title, null: false, default: ""
    t.text :body, null: false, default: ""
    t.references :user, null: false, foreign_key: true
    t.timestamps
  end

  create_table :tags do |t|
    t.string :name, null: false
    t.references :taggable, polymorphic: true, null: false
    t.timestamps
  end

  create_table :profiles do |t|
    t.references :user, null: false, foreign_key: true
    t.string :bio
    t.timestamps
  end

  create_table :avatars do |t|
    t.references :profile, foreign_key: true
    t.string :image_url
    t.timestamps
  end

  create_table :follows do |t|
    t.references :follower, null: false, foreign_key: {to_table: :users}
    t.references :followee, null: false, foreign_key: {to_table: :users}
    t.timestamps
  end
  add_index :follows, [:follower_id, :followee_id], unique: true

  create_table :notifications do |t|
    t.references :user, null: false, foreign_key: true
    t.references :sender, foreign_key: {to_table: :users}, null: true
    t.string :message, null: false, default: ""
    t.timestamps
  end

  create_table :communities do |t|
    t.string :name, null: false
    t.timestamps
  end

  create_join_table :communities, :users do |t|
    t.index :community_id
    t.index :user_id
    t.index [:community_id, :user_id], unique: true
  end

  create_table :admin_users do |t|
    t.string :name, null: false
  end

  create_table :admin_roles do |t|
    t.references :user, null: false, foreign_key: {to_table: :admin_users}
    t.string :name, null: false
  end

  create_table :admin_groups do |t|
    t.string :name, null: false
  end

  create_table :admin_groups_users, id: false do |t|
    t.references :group, null: false
    t.references :user, null: false
  end

  create_table :zoos do |t|
    t.string :name, null: false
  end

  create_table :animals do |t|
    t.string :type
    t.references :zoo, null: false
    t.string :name, null: false
  end

  create_table :toys do |t|
    t.references :animal, null: false
    t.string :name, null: false
  end

  create_table :documents do |t|
    t.string :title, null: false
  end

  create_table :external_attachments do |t|
    t.references :record, polymorphic: true, null: false
  end

  create_table :owners do |t|
    t.string :name, null: false
  end

  create_table :pets do |t|
    t.references :owner
    t.references :walker
    t.references :sitter, null: false
  end

  # Composite primary key, referenced by a composite foreign key.
  create_table :books, primary_key: [:shelf_id, :book_no] do |t|
    t.integer :shelf_id, null: false
    t.integer :book_no, null: false
    t.string :title, null: false
  end

  create_table :pages do |t|
    t.integer :shelf_id, null: false
    t.integer :book_no, null: false
    t.integer :number, null: false
  end

  create_table :accounts do |t|
    t.string :name, null: false
  end

  # Primary key that is also a foreign key.
  create_table :account_settings, primary_key: :account_id do |t|
    t.string :theme
  end

  create_table :licenses do |t|
    t.string :code, null: false
    t.string :country, null: false
    t.string :serial, null: false
    t.string :region
    t.string :region_code
    t.index [:code, :country], unique: true
    t.index :serial, unique: true
    t.index "lower(region_code)", name: "index_licenses_on_lower_region_code"
  end

  # Column types Active Record does not map (column.type is nil).
  create_table :gadgets do |t|
    t.column :shape, "geometry(4326)"
    t.column :spec, "weird type"
    t.column :vector, '"3dvector"'
    t.string :label
  end
end
