# Changelog

All notable changes to this project will be documented in this file. This project follows [Semantic Versioning](https://semver.org/).

## [0.7.0] - 2026-12-30

### Added

- `filters created_at: { as: :datetime_range }` filters a datetime column by date and time rather than whole days. A time zone select says which zone the times are in and lets people change it, starting from their own. Datetime columns still infer a plain date range. If your app has its own copy of `_filter_control.html.erb`, update it from the gem before using this filter

### Changed

- A filter's Clear and Apply are now buttons, side by side, rather than menu items. Filters that apply on click keep their Clear menu item
- A range filter has space above its To label
- The README describes the styling as having accessible defaults

## [0.6.1] - 2026-12-28

### Fixed

- A date range filter on a datetime column now includes the whole of its end date. The end date was compared as the midnight that starts it, so "to 1 July" left out everything that happened on 1 July. Days start and end in `Time.zone`, including a start date given as a `Date` in a `default:`, which was read in the server's own zone. This applies to any date-only end bound, including a `default:` and a `q[<attribute>_lteq]=2026-07-01` link, so an app that passed the day after to make up for it should now pass the day itself. An end bound with a time (`2026-07-01 10:00`) is still exact, and `date` columns are unaffected
- Index rows that share a sort value no longer repeat or go missing between pages. Ties are settled by primary key, in the direction of the sort, so tied rows may appear in a different order than before. A model without a primary key, and a scope with its own `group`, `from` or distinct `select`, keep their sort as it was

## [0.6.0] - 2026-11-11

### Added

- A resource can supply its own index row actions with a `_row_actions` partial at `app/views/layered/<resource>/_row_actions.html.erb`, rendered once per row with `record` as a local. It replaces the default `Edit`/`Delete` menu for that resource, keeping the index's search, filters, sorting and pagination, so menus that vary per record or per user no longer mean ejecting the whole index. A row whose partial renders nothing gets no menu, and the actions column appears only when at least one row on the page has one, so an index-only route can have row actions too. The default menu is now this partial too, and `rails g layered:resource:views` copies it

### Changed

- The index leaves out the actions column when no row on the page has a menu, such as a page where the policy denies every row. It used to show an empty column whenever edit or destroy was routed

### Fixed

- A partial the default views render by bare name, such as `_search` or `_filters`, is now picked up from `app/views/layered/<resource>/` when overridden there. The lookup context could be built before the resource was known, so its prefixes left out the per-resource directory and the gem's own partial always won

## [0.5.0] - 2026-11-11

### Fixed

- The "needs explicitly allowlisted" error raised for a configured model with no allowlist of its own now names the class being searched. An STI subclass of a configured model was reported as its parent

### Changed

- Refresh the development/test bundle to Rails 8.1.4, layered-ui-rails 0.28.1, Pagy 43.8.1, concurrent-ruby 1.3.8, SQLite 2.10.2, and compatible transitive updates.
- Raise runtime and development dependency minimums to the versions verified by the suite, retaining their current major-version ranges. Ruby >= 3.3 and Rails ~> 8.0 support are unchanged; Rails keeps its existing minimum so Rails 8.0 apps remain supported.

### Security

- Require Ransack >= 4.4.4 within the existing 4.x range, including the sort-link reflected XSS and open redirect fix for GHSA-58rx-96gf-w92x.
- A model the gem configures for Ransack no longer becomes fully searchable by the rest of the app. The scoped `ransackable_attributes`/`ransackable_associations` fell through to Ransack's builtin for any other caller. Because the override counted as an explicit definition, Ransack logged a deprecation warning and allowlisted every column and association, including fields like `encrypted_password`. Where the host app hasn't defined its own allowlist, another layered resource now gets an empty list, and any other caller gets the same "needs explicitly allowlisted" error Ransack raises for an unconfigured model. A host app that searched such a model outside a resource, and relied on the accidental widening, now needs to define `ransackable_attributes`/`ransackable_associations` on it

## [0.4.0] - 2026-10-04

### Added

- `lookup_attribute :uid` on a resource looks its records up by an attribute other than `id` - an unguessable token, a slug - with `find_by!` inside `scope`, so a record outside it is still a 404. The gem's own links (the primary column, row actions, `link:` columns into a nested resource, and parent breadcrumbs) put the same attribute in the URL. The default stays `:id`, with `scope.find` and `to_param` as before. `find_record(controller, id)` and `record_param(record)` are the override points behind it
- `link: false` on a column leaves the primary column unlinked, for a `render:` proc that links somewhere other than the edit form itself. Before, the gem wrapped such a proc's link in its own

## [0.3.1] - 2026-10-04

### Security

- A remote (`url:`) `belongs_to` filter no longer labels records outside the resource's `scope`. Its current values come from the query string, and the labels for the tag and combobox tokens were looked up with an unscoped `klass.where(id: ...)`, so hand-editing the id (`?q[user_id_in][]=`) revealed the name or e-mail of any record, including another tenant's. The lookup now only reads records the resource's `scope(controller)` references through the foreign key. Any other value shows its raw id instead.

## [0.3.0] - 2026-09-21

### Changed

- The index search box searches as the term is typed. The **Search** and **Clear** buttons are gone: the box submits into the index Turbo frame as the field changes, debounced so a typed word is one request rather than one per letter, and the field carries its own clear button - shown only once there is something to clear, and reachable by keyboard with Escape clearing the field too. A typed search `replace`s the history entry rather than pushing one, so Back leaves the index instead of replaying the term letter by letter; the term still lives in the URL, so a search stays shareable and survives a reload, and sort links, pagination and filter chips still advance.
- With no button press to signal a change, the number of results is now announced to screen readers after each search (`count:` is passed from `@pagy`), the caret is preserved across the frame re-render so a word is never interrupted mid-letter, and the box is a labelled `search` landmark. The form still submits on Enter and works without JavaScript.
- The two search branches on the index - one for resources with `filters`, one without - are now a single `_search.html.erb` partial, ejected by `rails g layered:resource:views` along with the rest. Because the active filters are hidden fields inside the search form, clearing the term keeps them, which is what `layered_search_clear_path` used to compute; that helper is still there for an ejected view that wants the same link.
- Requires `layered-ui-rails` ~> 0.27, which is where the type-to-search control (`live:`, `count:`, the in-field clear button) landed.

### Fixed

- The breadcrumb trail ends with the page it is on - the collection name on `index`, the record's label on `show`, **New** or **Edit** on the form pages - and only that last crumb is marked `aria-current="page"`. The trail used to stop at the parent record, and because `l_ui_breadcrumb_item` marks any unlinked crumb as the current page, a nested index pointed a screen reader at its parent while `show` marked nothing at all. Crumbs now go through a `layered_breadcrumb_item` helper that lets only the current one through unlinked, and a parent record links to its own show page when its resource routes `:show`, so the middle of a trail is no longer a dead end.

## [0.2.0] - 2026-09-10

### Routing and controllers

- `layered_resources :posts, layout: "manage"` renders a resource's pages inside one of the host app's layouts, and `layout: false` renders them with no layout at all. The option belongs to the route rather than the resource, so the same resource can be plain under `/posts` and wrapped in admin chrome under `/manage/posts`. Previously the only way to put a resource on an app layout was to eject a controller purely to write one `layout` line. A `layout` declared in an ejected controller still wins; a route declaring no layout resolves exactly as before, landing on the host's `ApplicationController` layout.

### Columns

- A column naming a method the model has no public answer for now raises before the table renders, naming the resource, the attribute, and the model, and suggesting the `delegate`. It used to surface as a bare `NoMethodError` from inside a column partial. Columns with a `render:` proc are exempt — the proc decides what to call, and `attribute:` is then only the header and sort key.

### Generators

- `rails g layered:resource talk speaker:references` now emits a `:speaker_id` field, which infers a combobox of the associated records. References stay out of `columns` (a raw foreign key is rarely the column an index wants), but excluding them from `fields` too left the generated form with no way to set the association — and since `belongs_to` is required by default, every create failed with "Speaker must exist". Polymorphic references stay out of both: setting one takes a `_type` as well.
- `rails g layered:resource:controller talk` now generates `TalksController` and advises `layered_resources :talks, controller: "talks"`. It used to generate `talk_controller.rb` and advise `layered_resources :talk`, which moved the collection from `/talks` to `/talk` and broke every path helper pointing at it.

## [0.1.0] - 2026-08-30

Initial release.

### Resource DSL

- `Layered::Resource::Base` DSL: `model`, `columns`, `fields`, `search_fields`, `default_sort`, `per_page`.
- `label_attribute :title` — the attribute a record is labelled by wherever the gem names one (the `show`/`edit` page titles, a row's actions menu, and its options in another resource's picker). Defaults to the primary column. A record whose labelling attribute is blank falls back through `name`/`title`/`label`/`email`, then the model's own `to_s` when it defines one, then `"Post #12"`.
- Resource inheritance for namespaced variants (e.g. `Admin::PostResource`), with `inherited_attribute` walking the ancestor chain so subclasses pick up their parent's declarations.
- Escape hatches: `scope`, `build_record`, and `after_save_path`.

### Routing and controllers

- `layered_resources` route helper with full CRUD, plus `only:`/`except:` to restrict actions. Incoherent combinations (`:new` without `:create`) raise at route-definition time rather than 404ing later.
- `layered_resources :foo, namespace: "Foo::Bar"` derives the resource class as `Foo::Bar::FooResource` and routes to `Foo::Bar::ResourcesController` when one is defined — the supported path for mounting resources inside an engine.
- `Layered::Resource::Controller` concern. An engine can define its own `<Namespace>::ResourcesController` inheriting from its own `ApplicationController` and `include Layered::Resource::Controller`, keeping auth/authorize `before_action`s wired correctly.
- Auth inherited from the host app's `ApplicationController`, so its `before_action`s (Devise and friends) apply with no extra configuration.
- `owned_by` scopes a resource to its owner, and raises `Layered::Resource::MissingOwnerError` when `via` returns nil so auth misconfiguration surfaces loudly instead of silently 404ing every request. Pass `allow_nil: true` to opt into public-with-scope behaviour. (No-op under `use_pundit`, where Pundit handles the policy gate.)
- `destroy` rescues `ActiveRecord::InvalidForeignKey` and `ActiveRecord::DeleteRestrictionError`, redirecting to the index with a flash rather than raising a 500.

### Index: search, sort, filters, pagination

- Index search, sort, and pagination via Ransack and Pagy.
- `filters :status, :created_at, user: { multiple: true }` — structured index filters rendered as an "Add filter" popover plus removable chips. Picking a filter adds an unset chip to the end of the row; its popover holds the controls, its ✕ removes it. Control and Ransack predicate are inferred from the column type (enum/`belongs_to` → multi-select via `_in`, with `multiple: false` for single-choice `_eq`; boolean → Yes/No; date/datetime → date range; numeric → number range; string → contains), and are overridable per attribute with `as:`/`collection:`/`multiple:`/`label:`/`pinned:`/`default:`. Pinned filters render as always-shown chips (no ✕, never in the add menu — which disappears entirely once every filter is pinned); a default applies when the request carries no state for the filter, and clearing writes an explicit blank so it does not re-apply. Filters, search, and sort round-trip each other as hidden fields, so they compose in the URL with no JavaScript.
- A select-type filter with more than `Layered::Resource.filter_combobox_threshold` (10) options renders as a type-ahead combobox rather than a checkbox list (or, single-choice, a menu of instant-apply links), so a `belongs_to` filter over a large table stays usable. The count is taken per request, after a `collection:` callable resolves, so the control follows the data; declaring `as: :select` or `as: :combobox` pins it either way.
- Filters accept `url:` (plus `min_chars:` and `text:`), fetching their options from an endpoint as the user types rather than rendering a collection up front. Such a filter is always a combobox. Give `url:` as a callable so it resolves per request in the view (`-> { user_options_path }`); the endpoint is an ordinary host-app action including `Layered::Ui::ComboboxOptions`, so it is authorised however any index is. An active remote filter's values are labelled server-side from the records, so its tag reads "User: Alice" rather than "User: 12".

### Forms

- Record pickers: a field naming a `belongs_to`'s foreign key (`user_id`) renders as a single-select combobox over the associated records — a type-ahead input whose selection becomes a removable token — rather than as the raw number the column holds. Options default to `klass.all`, labelled the way a `belongs_to` filter's are and resolved per request; the picker posts the plain foreign key, so the write path is unchanged. `as:` opts out, `collection:` replaces the options, and every other combobox option passes through to `l_ui_combobox`. Polymorphic associations are skipped, having no single class to fill a picker.
- A field on a `belongs_to`'s foreign key takes its required flag from the association's `optional:` rather than from a presence validator on the column, since `belongs_to` validates the presence of the *association* under an `if:` that ActiveRecord attaches for its own reasons.
- A field's `permit:` is strong-parameters configuration read by `permitted_params`, and is dropped before the field reaches the form layer. The form helper passes any key it does not recognise through to the field's input, where a stray `permit` would render as an HTML attribute on a `select` or text input — and raise outright on a `combobox`, whose helper takes named options only.

### Generators and i18n

- `layered:resource:scaffold`, `layered:resource`, `layered:resource:views`, `layered:resource:controller`, and `layered:resource:column` generators, plus `layered:resource:install_agent_skill` for the bundled agent skill.
- Flash messages are i18n-backed (`config/locales/en.yml`, key `layered.resource.flash.*`), overridable per-locale in the host app.

### Requirements

- Rails ~> 8.0, Ruby >= 3.3, and layered-ui-rails ~> 0.25 (>= 0.25.1, which is where the popover overflow fix the filter comboboxes depend on landed).
