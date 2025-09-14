# Quintessence Component Library

## Overview

The Quintessence Component Library provides a comprehensive set of reusable Elixir components built with Phoenix LiveView. This library implements the Atomic Design methodology, ensuring consistency, accessibility, and performance across all user interfaces.

## Foundation

### Design Tokens

#### Colors
```elixir
# Primary Colors
@quintessence_blue "#0066CC"
@quintessence_gray "#4A4A4A"
@quintessence_white "#FFFFFF"

# Semantic Colors
@success "#10B981"
@warning "#F59E0B"
@error "#EF4444"
@info "#3B82F6"
```

#### Typography
```elixir
# Font Families
@primary_font "Inter"
@monospace_font "JetBrains Mono"
@display_font "Inter Display"

# Type Scale
@h1_size "2.5rem"
@body_size "1rem"
@caption_size "0.75rem"
```

#### Spacing
```elixir
# Spacing Scale
@space_4 "4px"
@space_8 "8px"
@space_16 "16px"
@space_24 "24px"
@space_32 "32px"
```

## Atoms

### Button Component

#### Variants
- **Primary**: Main actions, high emphasis
- **Secondary**: Alternative actions, medium emphasis
- **Ghost**: Subtle actions, low emphasis
- **Danger**: Destructive actions, high caution

#### Usage
```elixir
# Primary Button
<.button variant="primary" phx-click="save">Save Changes</.button>

# Secondary Button
<.button variant="secondary" phx-click="cancel">Cancel</.button>

# Ghost Button
<.button variant="ghost" phx-click="learn_more">Learn More</.button>

# Danger Button
<.button variant="danger" phx-click="delete">Delete</.button>
```

#### Props
- `variant`: `"primary" | "secondary" | "ghost" | "danger"`
- `size`: `"sm" | "md" | "lg"`
- `disabled`: `boolean`
- `loading`: `boolean`
- `phx-click`: `string`

### Input Component

#### Types
- **Text**: Single line text input
- **Email**: Email address input
- **Password**: Password input with masking
- **Number**: Numeric input
- **Textarea**: Multi-line text input

#### Usage
```elixir
# Text Input
<.input
  type="text"
  name="username"
  placeholder="Enter username"
  value={@username}
/>

# Email Input
<.input
  type="email"
  name="email"
  placeholder="Enter email"
  value={@email}
/>

# Textarea
<.textarea
  name="description"
  placeholder="Enter description"
  rows="4"
  value={@description}
/>
```

#### Props
- `type`: `"text" | "email" | "password" | "number"`
- `name`: `string`
- `placeholder`: `string`
- `value`: `string`
- `disabled`: `boolean`
- `required`: `boolean`
- `error`: `string`

### Icon Component

#### Usage
```elixir
# Basic Icon
<.icon name="home" size="md" />

# Colored Icon
<.icon name="check" size="lg" class="text-success" />

# Interactive Icon
<.icon name="settings" size="sm" phx-click="open_settings" />
```

#### Available Icons
- `home`, `search`, `settings`, `menu`
- `add`, `edit`, `delete`, `share`, `download`
- `check`, `close`, `arrow_left`, `arrow_right`
- `user`, `chat`, `email`, `notification`

#### Props
- `name`: `string`
- `size`: `"xs" | "sm" | "md" | "lg" | "xl"`
- `class`: `string`

### Badge Component

#### Variants
- **Default**: Neutral information
- **Success**: Positive status
- **Warning**: Caution status
- **Error**: Problem status
- **Info**: Informational content

#### Usage
```elixir
# Status Badge
<.badge variant="success">Active</.badge>

# Count Badge
<.badge variant="info">3</.badge>

# Custom Badge
<.badge class="bg-purple-500 text-white">Premium</.badge>
```

#### Props
- `variant`: `"default" | "success" | "warning" | "error" | "info"`
- `class`: `string`

## Molecules

### Form Field Component

#### Usage
```elixir
<.form_field label="Email Address" error={@email_error}>
  <.input
    type="email"
    name="email"
    placeholder="Enter your email"
    value={@email}
  />
</.form_field>

<.form_field label="Password" required>
  <.input
    type="password"
    name="password"
    placeholder="Enter your password"
    value={@password}
  />
</.form_field>
```

#### Props
- `label`: `string`
- `error`: `string`
- `required`: `boolean`
- `help_text`: `string`

### Navigation Item Component

#### Usage
```elixir
<.nav_item active={@current_page == "home"} phx-click="navigate" phx-value-page="home">
  <.icon name="home" />
  <span>Home</span>
</.nav_item>

<.nav_item phx-click="navigate" phx-value-page="settings">
  <.icon name="settings" />
  <span>Settings</span>
</.nav_item>
```

#### Props
- `active`: `boolean`
- `disabled`: `boolean`
- `phx-click`: `string`
- `phx-value-*`: `string`

### Status Display Component

#### Usage
```elixir
<.status_display status="online">
  <.icon name="check_circle" />
  <span>System Online</span>
</.status_display>

<.status_display status="maintenance">
  <.icon name="warning" />
  <span>Maintenance Mode</span>
</.status_display>
```

#### Props
- `status`: `"online" | "offline" | "maintenance" | "error"`
- `message`: `string`

## Organisms

### Chat Widget Component

#### Usage
```elixir
<.chat_widget
  messages={@messages}
  current_user={@current_user}
  phx-submit="send_message"
>
  <:input_form let={f}>
    <.input
      field={f[:content]}
      placeholder="Type your message..."
      phx-debounce="300"
    />
    <.button type="submit">Send</.button>
  </:input_form>
</.chat_widget>
```

#### Props
- `messages`: `list`
- `current_user`: `map`
- `loading`: `boolean`
- `phx-submit`: `string`

### Status Indicator Component

#### Usage
```elixir
<.status_indicator status="connected" message="Connected to server">
  <:details>
    <p>Last sync: 2 minutes ago</p>
    <p>Latency: 45ms</p>
  </:details>
</.status_indicator>
```

#### Props
- `status`: `"connected" | "connecting" | "disconnected" | "error"`
- `message`: `string`
- `show_details`: `boolean`

### Pager Component

#### Usage
```elixir
<.pager
  current_page={@current_page}
  total_pages={@total_pages}
  phx-click="change_page"
>
</.pager>
```

#### Props
- `current_page`: `integer`
- `total_pages`: `integer`
- `page_size`: `integer`
- `total_items`: `integer`
- `phx-click`: `string`

### Search Interface Component

#### Usage
```elixir
<.search_interface
  query={@query}
  results={@results}
  loading={@loading}
  phx-change="search"
  phx-submit="search"
>
  <:filters>
    <.select name="category" options={@categories} />
    <.checkbox name="include_archived" label="Include archived" />
  </:filters>

  <:results let={result}>
    <div class="result-item">
      <h3><%= result.title %></h3>
      <p><%= result.description %></p>
    </div>
  </:results>
</.search_interface>
```

#### Props
- `query`: `string`
- `results`: `list`
- `loading`: `boolean`
- `placeholder`: `string`
- `phx-change`: `string`
- `phx-submit`: `string`

## Templates

### Dashboard Layout Template

#### Usage
```elixir
<.dashboard_layout current_user={@current_user} active_page={@active_page}>
  <:sidebar>
    <.nav_item active={@active_page == "dashboard"} phx-click="navigate" phx-value-page="dashboard">
      <.icon name="dashboard" />
      <span>Dashboard</span>
    </.nav_item>
    <.nav_item phx-click="navigate" phx-value-page="projects">
      <.icon name="folder" />
      <span>Projects</span>
    </.nav_item>
  </:sidebar>

  <:header>
    <h1>Dashboard</h1>
    <.button phx-click="new_project">New Project</.button>
  </:header>

  <:main>
    <!-- Main content -->
  </:main>
</.dashboard_layout>
```

### Modal Structure Template

#### Usage
```elixir
<.modal show={@show_modal} on_close="close_modal">
  <:header>
    <h2>Confirm Action</h2>
  </:header>

  <:body>
    <p>Are you sure you want to delete this item?</p>
  </:body>

  <:footer>
    <.button variant="secondary" phx-click="close_modal">Cancel</.button>
    <.button variant="danger" phx-click="confirm_delete">Delete</.button>
  </:footer>
</.modal>
```

#### Props
- `show`: `boolean`
- `size`: `"sm" | "md" | "lg" | "xl"`
- `on_close`: `string`

### Responsive Grid Template

#### Usage
```elixir
<.responsive_grid columns={3} gap="lg">
  <.grid_item>
    <!-- Content -->
  </.grid_item>
  <.grid_item span={2}>
    <!-- Wider content -->
  </.grid_item>
</.responsive_grid>
```

#### Props
- `columns`: `integer`
- `gap`: `"sm" | "md" | "lg"`
- `responsive`: `boolean`

## Pages

### Welcome Page

#### Structure
```elixir
<.welcome_page>
  <:hero>
    <h1>Welcome to Quintessence</h1>
    <p>Experience the next generation of intelligent interfaces.</p>
    <.button size="lg" phx-click="get_started">Get Started</.button>
  </:hero>

  <:features>
    <.feature_card
      icon="zap"
      title="Lightning Fast"
      description="Optimized performance for seamless interactions."
    />
    <.feature_card
      icon="shield"
      title="Secure & Private"
      description="Enterprise-grade security and privacy protection."
    />
  </:features>
</.welcome_page>
```

### Main Interface Page

#### Structure
```elixir
<.main_interface current_user={@current_user} active_view={@active_view}>
  <:sidebar>
    <!-- Navigation -->
  </:sidebar>

  <:main>
    <.chat_widget messages={@messages} />
  </:main>

  <:panels>
    <.status_indicator status={@connection_status} />
  </:panels>
</.main_interface>
```

## Implementation Guidelines

### Component Development
1. **Atomic Design**: Always build from atoms up
2. **Accessibility**: Include ARIA attributes and keyboard navigation
3. **Performance**: Use efficient LiveView patterns
4. **Testing**: Write comprehensive unit and integration tests

### Styling Conventions
1. **Tailwind CSS**: Use utility-first approach
2. **Design Tokens**: Always use CSS custom properties
3. **Responsive**: Mobile-first responsive design
4. **Dark Mode**: Support both light and dark themes

### State Management
1. **LiveView Assigns**: Use assigns for component state
2. **PubSub**: Use PubSub for cross-component communication
3. **Form Validation**: Client and server-side validation
4. **Error Handling**: Graceful error states and recovery

### Performance Optimization
1. **Lazy Loading**: Load components on demand
2. **Memoization**: Cache expensive computations
3. **Debouncing**: Prevent excessive updates
4. **Virtual Scrolling**: Handle large lists efficiently

---

This component library provides the foundation for building consistent, accessible, and performant user interfaces in Quintessence. All components follow established design patterns and accessibility standards.