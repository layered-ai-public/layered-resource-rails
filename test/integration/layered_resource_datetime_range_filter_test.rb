require "test_helper"

# ArticleResource filters created_at with `as: :datetime_range`: a date and
# time each way, read in a time zone people can change.
class LayeredResourceDatetimeRangeFilterTest < ActionDispatch::IntegrationTest
  setup do
    user = User.create!(email: "range@test.com", name: "Range",
                        password: "password1234", password_confirmation: "password1234")
    @early, @middle, @late = [9, 10, 11].map do |hour|
      Post.create!(title: "At #{hour}", body: "Body", user: user, created_at: Time.utc(2026, 7, 1, hour, 30))
    end
  end

  test "filters by date and time" do
    filter from: "2026-07-01T10:00", to: "2026-07-01T11:00"
    assert_equal ["At 10"], listed_titles
  end

  test "the end time includes the whole of its minute" do
    @middle.update_columns(created_at: Time.utc(2026, 7, 1, 10, 30, 59, 999_999))
    @late.update_columns(created_at: Time.utc(2026, 7, 1, 10, 31))

    filter from: "2026-07-01T10:30", to: "2026-07-01T10:30"
    assert_equal ["At 10"], listed_titles
  end

  test "times are read in the chosen zone, and the controls and tag say which" do
    # 19:00 to 20:00 in Tokyo (UTC+9) is 10:00 to 11:00 UTC.
    filter from: "2026-07-01T19:00", to: "2026-07-01T20:00", zone: "Tokyo"

    assert_equal ["At 10"], listed_titles
    assert_select "input[type='datetime-local'][name='q[created_at_gteq]'][value='2026-07-01T19:00']"
    assert_select "input[type='datetime-local'][name='q[created_at_lteq]'][value='2026-07-01T20:00']"
    assert_select "select[name='q[created_at_time_zone]'] option[selected][value='Tokyo']"
    assert_select "button[aria-label='Edit Created filter']",
                  text: /Created \(Tokyo\): 2026-07-01 19:00 – 20:00/
  end

  test "the tag names both dates when the range spans days" do
    filter from: "2026-07-01T10:00", to: "2026-07-02T11:00"
    assert_select "button[aria-label='Edit Created filter']",
                  text: /Created \(UTC\): 2026-07-01 10:00 – 2026-07-02 11:00/
  end

  test "a new filter starts on the browser's zone, one in use keeps its own" do
    get "/articles", params: { f: ["created_at"] }
    assert_match(/if \(true\) select\.value = zone/, response.body)

    filter from: "2026-07-01T10:00", to: nil
    assert_match(/if \(false\) select\.value = zone/, response.body)

    get "/articles", params: { f: ["created_at"], q: { created_at_time_zone: "Tokyo" } }
    assert_match(/if \(false\) select\.value = zone/, response.body)
  end

  test "a column with its own ransacker is still read in the chosen zone" do
    Post.ransacker(:created_at, type: :datetime) { Post.arel_table[:created_at] }

    filter from: "2026-07-01T19:00", to: "2026-07-01T20:00", zone: "Tokyo"
    assert_equal ["At 10"], listed_titles
  ensure
    Post._ransackers.delete("created_at")
  end

  test "without JavaScript the zone starts as the app's, listed even when Rails doesn't list it" do
    Time.use_zone("Europe/London") { get "/articles", params: { f: ["created_at"] } }
    assert_select "select[name='q[created_at_time_zone]'] option[selected][value='Europe/London']", count: 1

    # 11:00 to 12:00 in London in July is 10:00 to 11:00 UTC.
    Time.use_zone("Europe/London") { filter from: "2026-07-01T11:00", to: "2026-07-01T12:00" }
    assert_equal ["At 10"], listed_titles
  end

  test "an unknown zone falls back to the app's" do
    filter from: "2026-07-01T10:00", to: "2026-07-01T11:00", zone: "Atlantis"
    assert_equal ["At 10"], listed_titles
    assert_select "select[name='q[created_at_time_zone]'] option[selected][value='UTC']"

    get "/articles", params: { q: { created_at_gteq: "2026-07-01T11:00", created_at_time_zone: ["Tokyo"] } }
    assert_equal ["At 11"], listed_titles
  end

  test "a date with no time covers the whole day, and the controls show it" do
    @late.update_columns(created_at: Time.utc(2026, 7, 2))

    filter from: "2026-07-01", to: "2026-07-01"
    assert_equal ["At 10", "At 9"], listed_titles
    assert_select "input[name='q[created_at_gteq]'][value='2026-07-01T00:00']"
    assert_select "input[name='q[created_at_lteq]'][value='2026-07-01T23:59']"
  end

  test "a value that isn't a time is ignored" do
    filter from: "2026-13-45T10:00", to: "soon"
    assert_response :success
    assert_equal 3, listed_titles.size
  end

  test "searching keeps the zone, and removing the filter drops it" do
    filter from: "2026-07-01T19:00", to: nil, zone: "Tokyo"

    assert_select "form[role='search'] input[type='hidden'][name='q[created_at_time_zone]'][value='Tokyo']"
    remove = css_select("a[aria-label='Remove Created filter']").first
    assert_not_includes remove["href"], "time_zone"
    # The filter's own form posts the zone once, from the select.
    assert_select "form input[type='hidden'][name='q[created_at_time_zone]']", count: 1
  end

  test "a default time is shown in the zone and applied exactly" do
    filters = ArticleResource.instance_variable_get(:@filters)
    ArticleResource.filters(created_at: { as: :datetime_range, default: -> { { from: Time.utc(2026, 7, 1, 10, 30, 1) } } })

    get "/articles"
    assert_equal ["At 11"], listed_titles
    assert_select "input[name='q[created_at_gteq]'][value='2026-07-01T10:30']"

    # Links carry the default as text, and its zone, so they read back as the
    # same time whatever zone the next request is in.
    href = css_select("thead a").first["href"]
    Time.use_zone("Tokyo") { get href }
    assert_equal ["At 11"], listed_titles
    assert_select "input[type='datetime-local'][name='q[created_at_gteq]'][value='2026-07-01T10:30']"
  ensure
    ArticleResource.instance_variable_set(:@filters, filters)
  end

  test "a default with no times leaves the zone to the browser" do
    filters = ArticleResource.instance_variable_get(:@filters)
    ArticleResource.filters(created_at: { as: :datetime_range, default: -> { {} } })

    get "/articles", params: { f: ["created_at"] }
    assert_response :success
    assert_match "if (true) select.value = zone", response.body
  ensure
    ArticleResource.instance_variable_set(:@filters, filters)
  end

  private

  def filter(from:, to:, zone: nil)
    get "/articles", params: { q: { created_at_gteq: from, created_at_lteq: to, created_at_time_zone: zone }.compact }
    assert_response :success
  end

  def listed_titles
    css_select("tbody th").map { |cell| cell.text.strip }
  end
end
