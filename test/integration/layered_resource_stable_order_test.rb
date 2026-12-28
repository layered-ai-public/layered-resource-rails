require "test_helper"

# Rows that share a sort value have no order of their own, so the database may
# return them differently for each page. The index settles ties by primary key.
class LayeredResourceStableOrderTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(email: "order@test.com", name: "Order",
                         password: "password1234", password_confirmation: "password1234")
    time = Time.utc(2026, 7, 1)
    @posts = Array.new(20) do |n|
      Post.create!(title: "Post #{n}", body: "Body", user: @user, created_at: time)
    end
  end

  test "tied rows follow the primary key in the direction of the sort" do
    ids = @posts.map(&:id)

    assert_equal ids.reverse, paged_ids("comments_count desc")
    assert_equal ids, paged_ids("comments_count asc")
  end

  test "the default sort settles ties too" do
    assert_equal @posts.map(&:id).reverse, paged_ids(nil)
  end

  test "a sort the resource doesn't allow has no say in how ties settle" do
    # PostResource doesn't show, search or filter by id.
    assert_equal @posts.map(&:id).reverse, paged_ids(["comments_count desc", "id asc"])
  end

  test "a sort by the primary key is not repeated" do
    assert_order '"posts"."id" ASC', sort: "id asc"
  end

  test "every column of a composite primary key settles ties" do
    assert_order '"posts"."title" ASC, "posts"."user_id" ASC, "posts"."id" ASC',
                 primary_key: %w[user_id id]
  end

  test "a primary key that needs quoting settles ties" do
    # Not a real column here, so Rails doesn't add the table name to it.
    assert_order '"posts"."title" ASC, "user-id" ASC', primary_key: "user-id"
  end

  test "a model without a primary key keeps its sort as it is" do
    assert_order '"posts"."title" ASC', primary_key: nil
  end

  test "a grouped scope keeps its sort as it is" do
    assert_order '"posts"."title" ASC', scope: Post.group(:title).select(:title)
  end

  test "a distinct scope with its own select keeps its sort as it is" do
    assert_order '"posts"."title" ASC', scope: Post.distinct.select(:title)
    assert_order '"posts"."title" ASC', scope: Post.select("DISTINCT title")
    assert_order '"posts"."title" ASC', scope: Post.with(recent: Post.all).distinct.select(:title)
  end

  test "a scope with its own from keeps its sort as it is" do
    assert_order '"posts"."title" ASC', scope: Post.from(Post.select(:title), :posts)
  end

  private

  def paged_ids(sort)
    [1, 2].flat_map do |page|
      get "/posts", params: { q: { s: sort }.compact, page: page }
      assert_response :success
      controller.instance_variable_get(:@records).map(&:id)
    end
  end

  # For shapes the dummy app has no table for: checks the ORDER BY the index
  # would use, without running the query.
  def assert_order(expected, sort: "title asc", scope: Post.all, primary_key: "id")
    resource = Class.new(Layered::Resource::Base) do
      define_singleton_method(:name) { "AnonPostResource" }
      model Post
      columns [{ attribute: :id }, { attribute: :title }]
    end
    resource.configure_ransack
    index = Layered::Resource::ResourcesController.new
    index.instance_variable_set(:@resource, resource)
    index.instance_variable_set(:@q, scope.ransack({ s: sort }, auth_object: resource))

    original = Post.primary_key
    Post.primary_key = primary_key
    sql = index.send(:layered_index_records).to_sql
    assert_equal expected, sql.split("ORDER BY ").last
  ensure
    Post.primary_key = original
  end
end
