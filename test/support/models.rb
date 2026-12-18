# frozen_string_literal: true

require "active_record"

class ApplicationRecord < ActiveRecord::Base
  self.abstract_class = true
end

class User < ApplicationRecord
  has_many :posts, inverse_of: :user
  has_one :profile, inverse_of: :user
  has_one :avatar, through: :profile, inverse_of: :user

  has_many :follows, foreign_key: :follower_id, inverse_of: :follower
  has_many :followees, through: :follows, source: :followee, inverse_of: :followers

  has_many :reverse_follows, class_name: "Follow", foreign_key: :followee_id, inverse_of: :followee
  has_many :followers, through: :reverse_follows, source: :follower, inverse_of: :followees

  has_many :notifications, inverse_of: :user
  has_many :sent_notifications, class_name: "Notification", foreign_key: :sender_id, inverse_of: :sender

  has_many :tags, as: :taggable, dependent: :destroy, inverse_of: :taggable

  has_and_belongs_to_many :communities, inverse_of: :users
end

class Post < ApplicationRecord
  belongs_to :user, inverse_of: :posts

  has_many :tags, as: :taggable, dependent: :destroy, inverse_of: :taggable
end

class Tag < ApplicationRecord
  belongs_to :taggable, polymorphic: true, inverse_of: :tags
end

class Profile < ApplicationRecord
  belongs_to :user, inverse_of: :profile

  has_one :avatar, inverse_of: :profile, dependent: :destroy
end

class Avatar < ApplicationRecord
  belongs_to :profile, optional: true, inverse_of: :avatar
  has_one :user, through: :profile, inverse_of: :avatar
end

class Follow < ApplicationRecord
  belongs_to :follower, class_name: "User", inverse_of: :follows
  belongs_to :followee, class_name: "User", inverse_of: :reverse_follows
end

class Notification < ApplicationRecord
  belongs_to :user, inverse_of: :notifications
  belongs_to :sender, class_name: "User", optional: true, inverse_of: :sent_notifications
end

class Community < ApplicationRecord
  has_and_belongs_to_many :users, inverse_of: :communities
end

module Admin
  def self.table_name_prefix = "admin_"

  class User < ApplicationRecord
    has_many :roles, inverse_of: :user
    has_and_belongs_to_many :groups, inverse_of: :users
  end

  class Role < ApplicationRecord
    belongs_to :user, inverse_of: :roles
  end

  class Group < ApplicationRecord
    has_and_belongs_to_many :users, inverse_of: :groups
  end
end

# An abstract base class below ApplicationRecord, as in multi-database apps.
class SecondaryRecord < ApplicationRecord
  self.abstract_class = true
end

class Zoo < SecondaryRecord
  has_many :animals, inverse_of: :zoo
  has_many :dogs, inverse_of: :zoo
end

# Single Table Inheritance: Dog and Cat share the animals table.
class Animal < SecondaryRecord
  belongs_to :zoo, inverse_of: :animals
end

class Dog < Animal
  belongs_to :zoo, inverse_of: :dogs
  has_many :toys, inverse_of: :dog
end

class Cat < Animal
end

class Toy < ApplicationRecord
  belongs_to :dog, foreign_key: :animal_id, inverse_of: :toys
end

# A model outside ApplicationRecord, like ActiveStorage::Attachment.
class ExternalAttachment < ActiveRecord::Base
  belongs_to :record, polymorphic: true, inverse_of: :attachment
end

class Document < ApplicationRecord
  has_one :attachment, class_name: "ExternalAttachment", as: :record, inverse_of: :record
end

# Apps upgraded from Rails 4 often keep belongs_to_required_by_default = false.
class LegacyRecord < ApplicationRecord
  self.abstract_class = true
  self.belongs_to_required_by_default = false
end

class Owner < LegacyRecord
  has_many :pets, inverse_of: :owner
  has_many :walked_pets, class_name: "Pet", foreign_key: :walker_id, inverse_of: :walker
  has_many :sat_pets, class_name: "Pet", foreign_key: :sitter_id, inverse_of: :sitter
end

class Pet < LegacyRecord
  belongs_to :owner, inverse_of: :pets # optional by the config
  belongs_to :walker, class_name: "Owner", required: false, inverse_of: :walked_pets # legacy option
  belongs_to :sitter, class_name: "Owner", optional: false, inverse_of: :sat_pets # explicitly required
end

NAMESPACED_MODELS = [Admin::Group, Admin::Role, Admin::User].freeze

MODELS = [User, Post, Tag, Profile, Avatar, Follow, Notification, Community].freeze
