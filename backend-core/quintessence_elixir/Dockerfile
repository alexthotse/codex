# Production Dockerfile for Quintessence GUI
FROM elixir:1.15-alpine AS builder

# Install build dependencies
RUN apk add --no-cache \
    git \
    build-base \
    nodejs \
    npm \
    python3 \
    py3-pip \
    && rm -rf /var/cache/apk/*

# Set working directory
WORKDIR /app

# Install Hex and Rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# Copy mix files
COPY mix.exs mix.lock ./

# Install dependencies
RUN mix deps.get --only prod

# Copy application code
COPY . .

# Compile dependencies
RUN MIX_ENV=prod mix deps.compile

# Compile application
RUN MIX_ENV=prod mix compile

# Build release
RUN MIX_ENV=prod mix release --overwrite

# Production stage
FROM alpine:3.18

# Install runtime dependencies
RUN apk add --no-cache \
    openssl \
    ncurses-libs \
    libstdc++ \
    libgcc \
    && rm -rf /var/cache/apk/*

# Create non-root user
RUN addgroup -g 1001 -S quintessence && \
    adduser -S quintessence -u 1001

# Set working directory
WORKDIR /app

# Copy release from builder stage
COPY --from=builder /app/_build/prod/rel/quintessence_elixir ./

# Create necessary directories
RUN mkdir -p /app/livebook && \
    chown -R quintessence:quintessence /app

# Switch to non-root user
USER quintessence

# Set environment variables
ENV MIX_ENV=prod
ENV QUINTESSENCE_GUI=true
ENV LIVEBOOK_HOME=/app/livebook
ENV SECRET_KEY_BASE=${SECRET_KEY_BASE}
ENV DATABASE_URL=${DATABASE_URL}
ENV REDIS_URL=${REDIS_URL}
ENV PORT=4000
ENV LIVEBOOK_PORT=8080

# Health check
HEALTHCHECK --interval=30s --timeout=30s --start-period=5s --retries=3 \
    CMD curl -f http://localhost:4000/health || exit 1

# Expose ports
EXPOSE 4000 8080

# Start the application
CMD ["bin/quintessence_elixir", "start"]