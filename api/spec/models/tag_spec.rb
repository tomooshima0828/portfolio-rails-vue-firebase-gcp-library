require "rails_helper"

RSpec.describe Tag, type: :model do
  let(:tag) { Tag.new(name: "rails") }

  it "名前があれば、保存できる" do
    expect(tag.save).to be(true)
  end

  context "名前の前後に空白があり、大文字を含む場合" do
    before { tag.name = " Rails " }

    it "前後の空白を取り、小文字にそろえて保存する" do
      tag.save!
      expect(tag.reload.name).to eq("rails")
    end
  end

  context "名前が空の場合" do
    before { tag.name = "" }

    it "保存しない" do
      expect(tag.save).to be(false)
      expect(tag.errors).to include(:name)
    end
  end

  context "名前が20文字の場合" do
    before { tag.name = "あ" * 20 }

    it "保存できる" do
      expect(tag.save).to be(true)
    end
  end

  context "名前が21文字の場合" do
    before { tag.name = "あ" * 21 }

    it "保存しない" do
      expect(tag.save).to be(false)
      expect(tag.errors).to include(:name)
    end
  end

  context "同じ名前のタグがすでにある場合" do
    before { Tag.create!(name: "rails") }

    it "大文字で入れても、保存しない" do
      tag.name = "Rails"
      expect(tag.save).to be(false)
      expect(tag.errors).to include(:name)
    end
  end
end
