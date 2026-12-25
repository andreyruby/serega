# frozen_string_literal: true

require "support/activerecord"

RSpec.describe Serega do
  let(:serializer_class) { Class.new(described_class) }

  describe "Batch functionality" do
    it "allows to specify named batch loader by providing callable value" do
      serializer_class.batch(:foo, proc { |objects| objects })
      block_result = serializer_class.batch_loaders[:foo].load(1, 2)
      expect(block_result).to eq 1
    end

    it "allows to specify named batch loader by providing block" do
      serializer_class.batch(:foo) { |objects, context| [objects, context] }
      block_result = serializer_class.batch_loaders[:foo].load(1, 2)
      expect(block_result).to eq [1, 2]
    end

    it "allows to specify named batch loader by providing block with objects and keyword ctx: parameters" do
      serializer_class.batch(:foo) { |objects, ctx:| [objects, ctx] }
      block_result = serializer_class.batch_loaders[:foo].load(1, 2)
      expect(block_result).to eq [1, 2]
    end

    it "serializes attribute with `batch: <loader_name>` short form using default value resolution" do
      serializer_class.batch(:stats) { |users| users.to_h { |user| [user.id, user.id * 10] } }
      serializer_class.attribute(:likes_count, batch: :stats)

      user = double(id: 1)
      expect(serializer_class.to_h(user)).to eq(likes_count: 10)
    end

    it "serializes attribute with String `batch: <loader_name>` short form" do
      serializer_class.batch(:stats) { |users| users.to_h { |user| [user.id, user.id * 10] } }
      serializer_class.attribute(:likes_count, batch: "stats")

      user = double(id: 2)
      expect(serializer_class.to_h(user)).to eq(likes_count: 20)
    end

    it "checks only block or only value provided" do
      # no block and no value
      expect { serializer_class.batch(:foo) }
        .to raise_error(Serega::SeregaError, "Batch loader must be defined with a callable value or block")

      # block and value together
      expect { serializer_class.batch(:foo, proc {}) {} }
        .to raise_error(Serega::SeregaError, "Batch loader must be defined with a callable value or block")
    end

    context "when same named batch loader is used by multiple attributes" do
      subject(:result) { user_serializer.to_h([user1, user2], many: true) }

      let(:load_calls) { [] }
      let(:user1) { double(id: 1) }
      let(:user2) { double(id: 2) }

      let(:user_serializer) do
        calls = load_calls
        Class.new(Serega) do
          batch(:stats) do |objects|
            calls << objects.map(&:id)
            objects.each_with_object({}) { |obj, hash| hash[obj.id] = {comments: obj.id * 10, likes: obj.id * 100} }
          end

          attribute(:comments_count, batch: {use: :stats}, value: proc { |obj, batches:| batches[:stats][obj.id][:comments] })
          attribute(:likes_count, batch: {use: :stats}, value: proc { |obj, batches:| batches[:stats][obj.id][:likes] })
        end
      end

      it "loads the shared batch only once" do
        expect(result).to eq [
          {comments_count: 10, likes_count: 100},
          {comments_count: 20, likes_count: 200}
        ]
        expect(load_calls).to eq [[1, 2]]
      end
    end

    context "with a loader class that responds to .call" do
      subject(:result) { user_serializer.to_h(user, context: {multiplier: 10}) }

      let(:loader) do
        Class.new do
          def self.call(users, ctx)
            users.to_h { |user| [user.id, user.id * ctx[:multiplier]] }
          end
        end
      end

      let(:user_serializer) do
        stats_loader = loader
        Class.new(Serega) do
          batch :stats, stats_loader
          attribute :named_stat, batch: :stats
          attribute :inline_stat, batch: stats_loader
        end
      end

      let(:user) { double(id: 2) }

      it "serializes the values that the class loads" do
        expect(result).to eq(named_stat: 20, inline_stat: 20)
      end
    end

    context "when serialized objects are a non-Array enumerable" do
      let(:user_serializer) do
        Class.new(Serega) do
          batch(:stats) { |users| users.each_with_object({}) { |user, hash| hash[user.id] = user.id * 10 } }
          attribute(:stat, batch: {use: :stats}, value: proc { |user, batches:| batches[:stats][user.id] })
        end
      end

      it "batch loads objects gathered from the enumerable" do
        users = [double(id: 1), double(id: 2)].each # Enumerator, not an Array
        expect(user_serializer.to_h(users, many: true)).to eq [{stat: 10}, {stat: 20}]
      end
    end

    context "when many: true but a sole object is given" do
      it "wraps the object in an array instead of raising (:many serialization option)" do
        user_serializer = Class.new(Serega) { attribute :id }
        expect(user_serializer.to_h(double(id: 1), many: true)).to eq [{id: 1}]
      end

      it "wraps a sole relation object in an array (:many attribute option)" do
        comment_serializer = Class.new(Serega) { attribute :id }
        user_serializer = Class.new(Serega) do
          attribute :comments, serializer: comment_serializer, many: true
        end
        user = double(comments: double(id: 5)) # a sole object, not a collection
        expect(user_serializer.to_h(user)).to eq(comments: [{id: 5}])
      end
    end

    context "with some error in batch loader" do
      subject(:result) { user_serializer.to_h(user) }

      let(:user_serializer) do
        Class.new(Serega) do
          attribute :first_name, batch: proc { |_user| foo } # not existing variable call
        end
      end

      let(:user) { double }

      it "raises error with specified attribute name and serializer class" do
        expect { result }.to raise_error NameError,
          end_with("(when serializing the 'first_name' attribute in #{user_serializer}, #{user_serializer.attributes[:first_name].location})")
      end
    end

    context "with an inline batch loader and a named batch loader of the same name" do
      let(:user_serializer) do
        Class.new(Serega) do
          batch(:rating) { |users| users.to_h { |user| [user.id, :named] } }
          attribute :rating, batch: ->(users) { users.to_h { |user| [user.id, :inline] } }
          attribute :score, batch: :rating
        end
      end

      let(:user) { double(id: 1) }

      it "keeps the named batch loader for other attributes" do
        expect(user_serializer.to_h(user)).to eq(rating: :inline, score: :named)
        expect(user_serializer.batch_loaders[:rating].block).not_to eq user_serializer.attributes[:rating].inline_batch_loader.block
      end
    end

    context "with an inline batch loader and a :value option" do
      let(:user_serializer) do
        Class.new(Serega) do
          attribute :rating,
            batch: ->(users) { users.to_h { |user| [user.id, 5] } },
            value: proc { |user, batches:| batches[:rating][user.id] * 2 }
        end
      end

      let(:user) { double(id: 1) }

      it "passes the loaded batch to the :value option" do
        expect(user_serializer.to_h(user)).to eq(rating: 10)
      end
    end

    context "with a child serializer of a serializer with an inline batch loader" do
      let(:user_serializer) do
        Class.new(Serega) do
          attribute :rating, batch: ->(users) { users.to_h { |user| [user.id, 5] } }
        end
      end

      let(:child_serializer) { Class.new(user_serializer) }
      let(:user) { double(id: 1) }

      it "serializes the attribute with the inline loader" do
        expect(child_serializer.to_h(user)).to eq(rating: 5)
        expect(child_serializer.batch_loaders).to be_empty
      end
    end

    context "with a child serializer of a serializer with a named batch loader" do
      subject(:result) { child_serializer.to_h(user) }

      let(:user_serializer) do
        Class.new(Serega) do
          batch(:stats) { |users| users.to_h { |user| [user.id, user.id * 10] } }
          attribute :likes_count, batch: :stats
        end
      end

      let(:child_serializer) { Class.new(user_serializer) }
      let(:user) { double(id: 1) }

      it "serializes the attribute with the loader of the parent" do
        expect(result).to eq(likes_count: 10)
      end
    end

    context "when a child serializer redefines the batch loader" do
      let(:user_serializer) do
        Class.new(Serega) do
          batch(:stats) { |users| users.to_h { |user| [user.id, user.id * 10] } }
          attribute :likes_count, batch: :stats
        end
      end

      let(:child_serializer) do
        Class.new(user_serializer) do
          batch(:stats) { |users| users.to_h { |user| [user.id, user.id * 100] } }
        end
      end

      let(:user) { double(id: 1) }

      it "serializes the attribute of each serializer with its own loader" do
        expect(child_serializer.to_h(user)).to eq(likes_count: 100)
        expect(user_serializer.to_h(user)).to eq(likes_count: 10)
      end
    end

    context "with a presenter that overrides the id" do
      subject(:result) { user_serializer.to_h([user1, user2], context: {unit: "pts"}) }

      let(:loaded) { [] }
      let(:user1) { double(id: 1) }
      let(:user2) { double(id: 2) }

      let(:user_serializer) do
        loaded_users = loaded
        Class.new(Serega) do
          config.base_serializer = Serega

          batch(:score) do |users|
            loaded_users.concat(users)
            users.to_h { |user| [user.id, user.id * 10] }
          end

          attribute :id
          attribute :score, batch: true
          attribute :label, batch: :score, format: proc { |score, ctx| "#{score} #{ctx[:unit]}" }
          attribute :title, batch: :score, value: proc { |user, batches:| "#{user.id}: #{batches[:score][user.__getobj__.id]}" }
          attribute :caption, batch: :score, value: proc { |user, batches:| user.id }, format: proc { |id, ctx| "#{id} #{ctx[:unit]}" }

          attribute :badge, batch: ->(users) { users.to_h { |user| [user.id, "badge #{user.id}"] } } do
            attribute :name, method: :itself
          end

          presenter do
            def id
              "user-#{super}"
            end
          end
        end
      end

      it "loads the batches with the original objects and finds the values by their ids" do
        expect(result).to eq [
          {id: "user-1", score: 10, label: "10 pts", title: "user-1: 10", caption: "user-1 pts", badge: {name: "badge 1"}},
          {id: "user-2", score: 20, label: "20 pts", title: "user-2: 20", caption: "user-2 pts", badge: {name: "badge 2"}}
        ]

        expect(loaded).to match [equal(user1), equal(user2)]
      end
    end

    context "with a presenter and a loader that queries ActiveRecord by the objects", :with_rollback do
      subject(:result) { user_serializer.to_h([user1, user2]) }

      let(:user1) { AR::User.create!(first_name: "Felonious") }
      let(:user2) { AR::User.create!(first_name: "Lucy") }

      let(:user_serializer) do
        Class.new(Serega) do
          attribute :first_name
          attribute :saved_name, batch: ->(users) { AR::User.where(id: users).pluck(:id, :first_name).to_h }

          presenter do
            def first_name
              super.upcase
            end
          end
        end
      end

      it "finds the records" do
        expect(result).to eq [
          {first_name: "FELONIOUS", saved_name: "Felonious"},
          {first_name: "LUCY", saved_name: "Lucy"}
        ]
      end
    end
  end
end
