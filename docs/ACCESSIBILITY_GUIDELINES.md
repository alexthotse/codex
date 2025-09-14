# Quintessence Accessibility Guidelines

## Overview

Quintessence is committed to creating inclusive digital experiences that are accessible to all users, regardless of ability. These guidelines establish WCAG 2.1 AA compliance as the minimum standard, with additional best practices to exceed accessibility requirements.

## WCAG 2.1 AA Compliance Standards

### Principle 1: Perceivable

#### 1.1 Text Alternatives
- **All images must have alt text** describing the image content or function
- **Decorative images** use empty alt text (`alt=""`)
- **Complex images** provide detailed descriptions
- **Icons** include meaningful alt text or are hidden from screen readers

```elixir
# Good: Meaningful alt text
<img src="logo.png" alt="Quintessence - Intelligent Interface Platform">

# Good: Decorative image
<img src="divider.png" alt="" role="presentation">

# Good: Icon with screen reader text
<.icon name="search" aria-label="Search" />
```

#### 1.2 Time-based Media
- **Video content** includes synchronized captions
- **Audio content** provides transcripts
- **Media controls** are keyboard accessible
- **Auto-playing media** can be paused or stopped

#### 1.3 Adaptable
- **Semantic HTML** structure for screen readers
- **Heading hierarchy** (h1-h6) properly nested
- **Landmarks** identify page regions
- **Data tables** include proper headers

```elixir
# Good: Semantic structure
<header role="banner">
  <nav role="navigation" aria-label="Main navigation">
    <!-- navigation content -->
  </nav>
</header>

<main role="main">
  <h1>Page Title</h1>
  <!-- main content -->
</main>
```

#### 1.4 Distinguishable
- **Color contrast ratio** minimum 4.5:1 for normal text, 3:1 for large text
- **Color is not the only way** information is conveyed
- **Text can be resized** up to 200% without loss of functionality
- **Audio content** has adjustable volume

### Principle 2: Operable

#### 2.1 Keyboard Accessible
- **All functionality** available via keyboard
- **No keyboard traps** - users can navigate away
- **Visible focus indicators** with sufficient contrast
- **Logical tab order** follows visual order

```elixir
# Good: Keyboard navigation
<.button phx-click="action" tabindex="0">
  Action Button
</.button>

# Focus management
def handle_event("open_modal", _, socket) do
  {:noreply, push_event(socket, "focus", %{id: "modal-title"})}
end
```

#### 2.2 Enough Time
- **Time limits** can be turned off or extended
- **Moving content** can be paused
- **Blinking content** stops within 5 seconds
- **Auto-updating content** can be paused

#### 2.3 Seizures and Physical Reactions
- **No content flashes** more than 3 times per second
- **Photosensitive epilepsy** considerations for animations

#### 2.4 Navigable
- **Multiple navigation methods** (links, headings, landmarks)
- **Bypass blocks** skip repetitive content
- **Page titles** are descriptive and unique
- **Focus order** preserves meaning

### Principle 3: Understandable

#### 3.1 Readable
- **Language** specified in HTML lang attribute
- **Unusual words** and abbreviations explained
- **Reading level** appropriate for audience
- **Pronunciation** guidance for difficult words

#### 3.2 Predictable
- **Consistent navigation** across pages
- **Consistent identification** of components
- **No unexpected changes** in context
- **Error prevention** for legal/financial/data entry

#### 3.3 Input Assistance
- **Error identification** with text descriptions
- **Error suggestions** provided
- **Success confirmations** for actions
- **Accessible form labels** and instructions

```elixir
# Good: Error handling
<.form_field label="Email" error={@email_error}>
  <.input
    type="email"
    name="email"
    aria-describedby="email-error"
    value={@email}
  />
  <div id="email-error" class="error-message">
    <%= @email_error %>
  </div>
</.form_field>
```

### Principle 4: Robust

#### 4.1 Compatible
- **HTML validation** passes
- **ARIA attributes** used appropriately
- **Name, role, value** exposed to assistive technologies
- **Status messages** announced to screen readers

## Implementation Guidelines

### ARIA Attributes

#### Common ARIA Patterns
```elixir
# Live regions for dynamic content
<div aria-live="polite" role="status">
  <%= @status_message %>
</div>

# Form validation
<input
  aria-invalid={@has_error}
  aria-describedby={@has_error && "error-#{@field}"}
/>

# Modal dialogs
<div role="dialog" aria-modal="true" aria-labelledby="dialog-title">
  <h2 id="dialog-title">Dialog Title</h2>
  <!-- content -->
</div>
```

#### ARIA Landmark Roles
- `banner` - Site header
- `navigation` - Navigation menus
- `main` - Main content
- `complementary` - Sidebar content
- `contentinfo` - Footer information
- `search` - Search functionality
- `application` - Web applications

### Keyboard Navigation

#### Focus Management
- **Tab order** follows logical reading order
- **Focus indicators** are visible and high contrast
- **Modal focus** trapped within modal
- **Focus restoration** after modal close

```elixir
# Focus trap in modal
def handle_event("trap_focus", %{"key" => "Tab", "shiftKey" => shift}, socket) do
  # Implement focus trapping logic
  {:noreply, socket}
end
```

#### Keyboard Shortcuts
- **Custom shortcuts** don't conflict with browser shortcuts
- **Documented shortcuts** in help section
- **Optional shortcuts** with alternatives
- **Single key shortcuts** avoid common keys

### Screen Reader Support

#### Semantic HTML
```elixir
# Good: Semantic buttons
<button type="button" phx-click="action">
  Save Changes
</button>

# Avoid: Div as button
<div role="button" tabindex="0" phx-click="action">
  Save Changes
</div>
```

#### Screen Reader Text
```elixir
# Hidden text for context
<span class="sr-only">Step 1 of 3</span>

# Icon with screen reader label
<.icon name="close" aria-label="Close dialog" />
```

### Color and Contrast

#### Contrast Requirements
- **Normal text**: 4.5:1 minimum contrast ratio
- **Large text**: 3:1 minimum contrast ratio
- **UI components**: 3:1 minimum contrast ratio
- **Focus indicators**: 3:1 minimum contrast ratio

#### Color Usage Guidelines
- **Color alone** doesn't convey information
- **Color combinations** tested for accessibility
- **High contrast mode** support
- **User preference** for color schemes

### Motion and Animation

#### Animation Guidelines
- **Motion sensitivity** - respect `prefers-reduced-motion`
- **Animation duration** - keep under 5 seconds
- **Pause controls** - for auto-playing animations
- **Flashing content** - avoid or make controllable

```css
/* Respect user motion preferences */
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after {
    animation-duration: 0.01ms !important;
    animation-iteration-count: 1 !important;
    transition-duration: 0.01ms !important;
  }
}
```

### Testing and Validation

#### Automated Testing
- **Lighthouse accessibility** scores > 90
- **axe-core** automated testing
- **Color contrast** validation
- **HTML validation** checks

#### Manual Testing
- **Keyboard navigation** testing
- **Screen reader** compatibility
- **Zoom testing** (200% and 400%)
- **High contrast** mode testing

#### User Testing
- **Assistive technology** users
- **Cognitive accessibility** testing
- **Motor impairment** considerations
- **Visual impairment** testing

### Component Accessibility

#### Button Component
```elixir
def button(assigns) do
  ~H"""
  <button
    type={@type || "button"}
    class={button_classes(assigns)}
    disabled={@disabled}
    aria-disabled={@disabled}
    phx-click={@phx_click}
    phx-value-id={@id}
  >
    <%= render_slot(@inner_block) %>
  </button>
  """
end
```

#### Form Components
```elixir
def input(assigns) do
  ~H"""
  <div class="form-field">
    <label for={@id} class="form-label">
      <%= @label %>
      <%= if @required, do: "*" %>
    </label>
    <input
      type={@type}
      id={@id}
      name={@name}
      value={@value}
      placeholder={@placeholder}
      required={@required}
      aria-invalid={@error && true}
      aria-describedby={@error && "#{@id}-error"}
      class={input_classes(assigns)}
    />
    <%= if @error do %>
      <div id={"#{@id}-error"} class="error-message" role="alert">
        <%= @error %>
      </div>
    <% end %>
  </div>
  """
end
```

### Documentation and Training

#### Accessibility Checklist
- [ ] Images have appropriate alt text
- [ ] Color contrast meets WCAG standards
- [ ] Keyboard navigation works
- [ ] Screen reader compatibility verified
- [ ] Focus management implemented
- [ ] ARIA attributes used correctly
- [ ] Semantic HTML structure
- [ ] Error messages are descriptive
- [ ] Form labels are associated
- [ ] Page has proper title
- [ ] Landmarks identify page regions

#### Team Training
- **Accessibility awareness** training for all team members
- **Regular audits** of existing features
- **Accessibility champions** in each team
- **Inclusive design** workshops
- **Assistive technology** familiarization

### Continuous Improvement

#### Monitoring and Metrics
- **Accessibility scores** tracked over time
- **User feedback** collected and analyzed
- **Issue tracking** for accessibility bugs
- **Performance metrics** include accessibility

#### Legal and Compliance
- **ADA compliance** for US users
- **Section 508** for government use
- **EN 301 549** for European accessibility
- **Regular audits** and certifications

---

These accessibility guidelines ensure Quintessence provides an inclusive experience for all users. Accessibility is not a feature to be added later, but a fundamental aspect of design and development from the beginning.