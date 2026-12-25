# frozen_string_literal: true

RSpec.describe Serega::SeregaValidations::Attribute::CheckOptBatch do
  subject(:check) { described_class.call(serializer, name, opts) }

  let(:serializer) { Class.new(Serega) }
  let(:name) { :test_loader }
  let(:opts) { {} }

  before do
    serializer.batch_loaders[:test_loader] = proc {}
  end

  it "allows no :batch option" do
    opts[:foo] = nil
    expect { check }.not_to raise_error
  end

  it "allows :batch option to be true" do
    opts[:batch] = true
    expect { check }.not_to raise_error
  end

  context "when :batch is true and no loader is named after the attribute" do
    let(:name) { :likes_count }

    it "raises an error" do
      opts[:batch] = true
      expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:likes_count` is not defined"
    end
  end

  it "allows :batch option to be a proc" do
    opts[:batch] = proc {}
    expect { check }.not_to raise_error
  end

  it "allows :batch option to be a symbol of defined loader" do
    opts[:batch] = :test_loader
    expect { check }.not_to raise_error
  end

  it "allows :batch option to be a string of defined loader" do
    opts[:batch] = "test_loader"
    expect { check }.not_to raise_error
  end

  it "raises error when batch loader is not defined" do
    opts[:batch] = :undefined_loader
    expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:undefined_loader` is not defined"
  end

  context "when :batch is a hash" do
    it "checks allowed keys" do
      opts[:batch] = {use: :test_loader, id: :id, foo: nil}
      expect { check }.to raise_error Serega::SeregaError, /foo/
    end

    it "allows :use option with defined loader" do
      opts[:batch] = {use: :test_loader}
      expect { check }.not_to raise_error
    end

    it "allows :use option with proc" do
      opts[:batch] = {use: proc {}}
      expect { check }.not_to raise_error
    end

    it "allows sole :id option" do
      opts[:batch] = {id: :other_id}
      expect { check }.not_to raise_error
    end

    context "with sole :id option and no loader named after the attribute" do
      let(:name) { :likes_count }

      it "raises an error" do
        opts[:batch] = {id: :other_id}
        expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:likes_count` is not defined"
      end
    end

    it "raises error when :use loader is not defined" do
      opts[:batch] = {use: :undefined_loader}
      expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:undefined_loader` is not defined"
    end

    it "allows :id option with symbol" do
      opts[:batch] = {use: :test_loader, id: :id}
      expect { check }.not_to raise_error
    end

    it "allows :id option with string" do
      opts[:batch] = {use: :test_loader, id: "id"}
      expect { check }.not_to raise_error
    end

    it "raises error when :id is not a symbol or string" do
      opts[:batch] = {use: :test_loader, id: 123}
      expect { check }.to raise_error Serega::SeregaError, "Invalid batch option `:id` value, it can be a Symbol or a String"
    end
  end

  context "with the :presenter option and an inline loader" do
    let(:opts) { {batch: {use: proc {}, presenter: presenter}} }
    let(:presenter) { false }

    it "allows a boolean" do
      expect { check }.not_to raise_error
    end

    context "when the value is not a boolean" do
      let(:presenter) { nil }

      it "raises an error" do
        expect { check }
          .to raise_error Serega::SeregaError, "Invalid option :presenter => nil. Must have a boolean value"
      end
    end
  end

  context "with the :presenter option and a named loader" do
    let(:opts) { {batch: {use: :test_loader, presenter: false}} }

    it "raises an error" do
      expect { check }.to raise_error Serega::SeregaError, <<~ERR.strip
        Option `batch.presenter` should not be used with a named loader
        (hint: set it in the loader definition: `batch :name, loader, presenter: false`)
      ERR
    end
  end

  context "with multiple loaders" do
    before do
      serializer.batch_loaders[:loader1] = proc {}
      serializer.batch_loaders[:loader2] = proc {}
    end

    it "allows multiple loaders with :value option" do
      opts[:batch] = {use: [:loader1, :loader2]}
      opts[:value] = proc {}
      expect { check }.not_to raise_error
    end

    it "raises error when multiple loaders without :value option" do
      opts[:batch] = {use: [:loader1, :loader2]}
      expect { check }.to raise_error Serega::SeregaError, "Attribute :value option should be provided when selecting multiple batch loaders"
    end

    it "raises error when multiple loaders with :id option" do
      opts[:batch] = {use: [:loader1, :loader2], id: :id}
      expect { check }.to raise_error Serega::SeregaError, "Option `batch.id` should not be used with multiple loaders provided in `batch.use`"
    end

    it "raises error when one of multiple loaders is not defined" do
      opts[:batch] = {use: [:loader1, :undefined_loader]}
      opts[:value] = proc {}
      expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:undefined_loader` is not defined"
    end
  end

  context "with edge cases" do
    it "raises error when batch loader name is nil" do
      opts[:batch] = nil
      expect { check }.to raise_error Serega::SeregaError, "Invalid option :batch => nil. Must have a Hash value"
    end

    it "raises error when batch loader name is empty string" do
      opts[:batch] = ""
      expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `\"\"` is not defined"
    end

    it "raises error when batch loader name is empty symbol" do
      opts[:batch] = :""
      expect { check }.to raise_error Serega::SeregaError, "Batch loader with name `:\"\"` is not defined"
    end

    it "raises error when :batch is array but not in :use" do
      opts[:batch] = [:test_loader]
      expect { check }.to raise_error Serega::SeregaError, "Invalid option :batch => [:test_loader]. Must have a Hash value"
    end

    it "raises error when :batch is number" do
      opts[:batch] = 123
      expect { check }.to raise_error Serega::SeregaError, "Invalid option :batch => 123. Must have a Hash value"
    end
  end

  context "with other options" do
    it "prohibits to use :id with :value option" do
      opts.merge!(batch: {use: :test_loader, id: :id}, value: proc {})
      expect { check }.to raise_error Serega::SeregaError, "Option `batch.id` should not be used when :value option provided directly"
    end

    it "allows :id without :value option" do
      opts[:batch] = {use: :test_loader, id: :id}
      expect { check }.not_to raise_error
    end
  end
end
