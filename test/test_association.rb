require "test_helper"

require "minitest/autorun"

describe Arerd::Association do
  describe ".build" do
    describe "belongs_to optionality" do
      def parent_side(model, name)
        Arerd::Association.build(model.reflect_on_association(name)).left_side_multiplicity
      end

      it "is optional when belongs_to_required_by_default is false" do
        assert_equal :optional_one, parent_side(Owner, :pets)
        assert Pet.new(sitter: Owner.new(name: "s")).valid?, "Rails itself must treat owner as optional"
      end

      it "honours the legacy required: false option" do
        assert_equal :optional_one, parent_side(Owner, :walked_pets)
      end

      it "is required when declared optional: false despite the config" do
        assert_equal :one, parent_side(Owner, :sat_pets)
      end

      it "is required by default in a Rails application" do
        assert_equal :one, parent_side(User, :posts)
      end
    end

    describe "has_one and belongs_to associations" do
      it "creates a :one - :optional_one association" do
        assoc = User.reflect_on_association(:profile)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal User
        expect(arerd_assoc.right_model).must_equal Profile
        expect(arerd_assoc.left_association_name).must_equal :profile
        expect(arerd_assoc.right_association_name).must_equal :user
        expect(arerd_assoc.left_side_multiplicity).must_equal :one
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_one
      end
    end

    describe "has_one and belongs_to (optional) associations" do
      it "creates a :optional_one - :optional_one association" do
        assoc = Profile.reflect_on_association(:avatar)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal Profile
        expect(arerd_assoc.right_model).must_equal Avatar
        expect(arerd_assoc.left_association_name).must_equal :avatar
        expect(arerd_assoc.right_association_name).must_equal :profile
        expect(arerd_assoc.left_side_multiplicity).must_equal :optional_one
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_one
      end
    end

    describe "has_many and belongs_to associations" do
      it "creates a :one - :optional_many association" do
        assoc = User.reflect_on_association(:posts)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal User
        expect(arerd_assoc.right_model).must_equal Post
        expect(arerd_assoc.left_association_name).must_equal :posts
        expect(arerd_assoc.right_association_name).must_equal :user
        expect(arerd_assoc.left_side_multiplicity).must_equal :one
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_many
      end
    end

    describe "has_many and belongs_to (optional) associations" do
      it "creates a :optional_one - :optional_many association" do
        assoc = User.reflect_on_association(:sent_notifications)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal User
        expect(arerd_assoc.right_model).must_equal Notification
        expect(arerd_assoc.left_association_name).must_equal :sent_notifications
        expect(arerd_assoc.right_association_name).must_equal :sender
        expect(arerd_assoc.left_side_multiplicity).must_equal :optional_one
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_many
      end
    end

    describe "has_and_belongs_to_many associations" do
      it "creates a :optional_many - :optional_many association" do
        assoc = Community.reflect_on_association(:users)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal Community
        expect(arerd_assoc.right_model).must_equal User
        expect(arerd_assoc.left_association_name).must_equal :users
        expect(arerd_assoc.right_association_name).must_equal :communities
        expect(arerd_assoc.left_side_multiplicity).must_equal :optional_many
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_many
      end
    end

    describe "has_many and belongs_to (polymorphic) associations" do
      it "creates a :one - :optional_many association" do
        assoc = User.reflect_on_association(:tags)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc.left_model).must_equal User
        expect(arerd_assoc.right_model).must_equal Tag
        expect(arerd_assoc.left_association_name).must_equal :tags
        expect(arerd_assoc.right_association_name).must_equal :taggable
        expect(arerd_assoc.left_side_multiplicity).must_equal :one
        expect(arerd_assoc.right_side_multiplicity).must_equal :optional_many
      end
    end

    describe "has_many through associations" do
      it "does not create an association for has_many through" do
        assoc = User.reflect_on_association(:followees)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc).must_be_nil
      end
    end

    describe "has_one through associations" do
      it "does not create an association for has_one through" do
        assoc = User.reflect_on_association(:avatar)
        arerd_assoc = Arerd::Association.build(assoc)

        expect(arerd_assoc).must_be_nil
      end
    end
  end

  describe ".new" do
    def build_with(multiplicity)
      Arerd::Association.new(
        left_model: User, left_key: "id", left_association_name: :posts,
        right_model: Post, right_key: "user_id", right_association_name: :user,
        left_side_multiplicity: multiplicity, right_side_multiplicity: :optional_many
      )
    end

    it "accepts the multiplicities the template draws" do
      %i[one optional_one optional_many].each { |multiplicity| build_with(multiplicity) }
    end

    it "rejects other multiplicities instead of drawing an invalid line" do
      %i[bogus many].each do |multiplicity|
        error = assert_raises(ArgumentError) { build_with(multiplicity) }
        assert_includes error.message, multiplicity.inspect
      end
    end
  end

  describe ".build_associations_from_models" do
    it "builds associations from all models" do
      associations = Arerd::Association.build_associations_from_models(MODELS)

      expect(associations.size).must_equal 10
    end
  end
end
