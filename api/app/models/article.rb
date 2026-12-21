class Article < ApplicationRecord
  belongs_to :member
  # 記事を削除したとき、タグとのつながりの行も削除する。タグの行(tags)は、ほかの記事でも使うので残す
  has_many :article_tags, dependent: :destroy
  has_many :tags, through: :article_tags
  # 記事を削除したとき、その記事のブックマークの行も削除する。外部キーがあるので、残したままでは記事を削除できない
  has_many :bookmarks, dependent: :destroy

  validates :title, presence: true, length: { maximum: 100 }
  validates :body, presence: true
  validate :tag_names_within_limits

  after_save :save_tags

  # 入れた名前を、Tag と同じ規則でそろえ、空の名前と重複を除いて覚えておく。タグの行は、ここではまだ作らない
  def tag_names=(names)
    @tag_names = Array(names).map { |name| Tag.normalize_value_for(:name, name.to_s) }.compact_blank.uniq
  end

  def tag_names
    (@tag_names || tags.map(&:name)).sort
  end

  private

  def tag_names_within_limits
    return if @tag_names.nil?

    errors.add(:tag_names, "must be 5 or fewer") if @tag_names.size > 5
    errors.add(:tag_names, "must each be 20 characters or fewer") if @tag_names.any? { |name| name.length > 20 }
  end

  # 記事の保存と同じトランザクションの中で、タグを探すか作り、付け替える
  def save_tags
    return if @tag_names.nil?

    self.tags = @tag_names.map { |name| Tag.find_or_create_by!(name:) }
    @tag_names = nil
  end
end
