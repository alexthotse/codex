#!/bin/bash

# Production Deployment Script for Quintessence GUI
# This script handles the complete production deployment process

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
PROJECT_NAME="quintessence-gui"
DOCKER_COMPOSE_FILE="docker-compose.prod.yml"
ENV_FILE=".env.production"

# Functions
print_header() {
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║${NC} ${GREEN}🚀 QUINTESSENCE PRODUCTION DEPLOYMENT${NC} ${BLUE}║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
}

print_step() {
    echo -e "${BLUE}🔄 $1${NC}"
}

print_success() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

# Check prerequisites
check_prerequisites() {
    print_step "Checking prerequisites..."

    # Check if Docker is installed
    if ! command -v docker &> /dev/null; then
        print_error "Docker is not installed. Please install Docker first."
        exit 1
    fi
    print_success "Docker found"

    # Check if Docker Compose is installed
    if ! command -v docker-compose &> /dev/null && ! docker compose version &> /dev/null; then
        print_error "Docker Compose is not installed. Please install Docker Compose first."
        exit 1
    fi
    print_success "Docker Compose found"

    # Check if .env.production file exists
    if [ ! -f "$ENV_FILE" ]; then
        print_warning "Environment file $ENV_FILE not found. Creating template..."
        create_env_template
        print_error "Please configure $ENV_FILE with your production settings and run this script again."
        exit 1
    fi
    print_success "Environment file found"
}

# Create environment template
create_env_template() {
    cat > .env.production << EOF
# Database Configuration
DB_USER=quintessence
DB_PASSWORD=CHANGE_THIS_STRONG_PASSWORD
DATABASE_URL=postgresql://quintessence:CHANGE_THIS_STRONG_PASSWORD@postgres:5432/quintessence_prod

# Redis Configuration
REDIS_PASSWORD=CHANGE_THIS_STRONG_PASSWORD
REDIS_URL=redis://:CHANGE_THIS_STRONG_PASSWORD@redis:6379

# Application Secrets
SECRET_KEY_BASE=CHANGE_THIS_TO_A_STRONG_RANDOM_SECRET_KEY_BASE_64_CHARS_MIN
SIGNING_SALT=CHANGE_THIS_TO_A_STRONG_RANDOM_SALT
ENCRYPTION_SALT=CHANGE_THIS_TO_A_STRONG_RANDOM_SALT

# Livebook Configuration
LIVEBOOK_PASSWORD=CHANGE_THIS_TO_A_STRONG_PASSWORD
LIVEBOOK_PORT=8080

# AI Configuration
AI_API_KEY=your_openai_api_key_here
AI_PROVIDER=openai
AI_MODEL=gpt-4

# Email Configuration (optional)
SMTP_USERNAME=your_smtp_username
SMTP_PASSWORD=your_smtp_password
SMTP_RELAY=smtp.gmail.com

# Monitoring
GRAFANA_PASSWORD=CHANGE_THIS_TO_A_STRONG_PASSWORD

# SSL Configuration (optional)
SSL_CERT_PATH=/etc/ssl/certs/quintessence.crt
SSL_KEY_PATH=/etc/ssl/private/quintessence.key

# Backup Configuration
BACKUP_SCHEDULE=0 2 * * *
BACKUP_RETENTION=30

# Performance Tuning
POOL_SIZE=20
RATE_LIMIT_REQUESTS=1000
RATE_LIMIT_WINDOW=60
CACHE_TTL=3600
METRICS_INTERVAL=30000
EOF
}

# Pre-deployment checks
pre_deployment_checks() {
    print_step "Running pre-deployment checks..."

    # Check if required ports are available
    if lsof -Pi :4000 -sTCP:LISTEN -t >/dev/null ; then
        print_warning "Port 4000 is already in use"
    fi

    if lsof -Pi :8080 -sTCP:LISTEN -t >/dev/null ; then
        print_warning "Port 8080 is already in use"
    fi

    if lsof -Pi :5432 -sTCP:LISTEN -t >/dev/null ; then
        print_warning "Port 5432 is already in use"
    fi

    # Validate environment variables
    source $ENV_FILE

    if [ "$SECRET_KEY_BASE" = "CHANGE_THIS_TO_A_STRONG_RANDOM_SECRET_KEY_BASE_64_CHARS_MIN" ]; then
        print_error "SECRET_KEY_BASE is not configured. Please update $ENV_FILE"
        exit 1
    fi

    if [ "$DB_PASSWORD" = "CHANGE_THIS_STRONG_PASSWORD" ]; then
        print_error "Database password is not configured. Please update $ENV_FILE"
        exit 1
    fi

    print_success "Pre-deployment checks completed"
}

# Build and deploy
deploy() {
    print_step "Starting deployment process..."

    # Load environment variables
    set -a
    source $ENV_FILE
    set +a

    # Stop existing containers
    print_step "Stopping existing containers..."
    docker-compose -f $DOCKER_COMPOSE_FILE down || true

    # Remove old images (optional)
    if [ "$1" = "--clean" ]; then
        print_step "Removing old images..."
        docker-compose -f $DOCKER_COMPOSE_FILE down --rmi all || true
    fi

    # Build images
    print_step "Building Docker images..."
    docker-compose -f $DOCKER_COMPOSE_FILE build --no-cache

    # Start services
    print_step "Starting services..."
    docker-compose -f $DOCKER_COMPOSE_FILE up -d

    # Wait for services to be healthy
    print_step "Waiting for services to be healthy..."
    sleep 30

    # Run database migrations (if applicable)
    print_step "Running database setup..."
    docker-compose -f $DOCKER_COMPOSE_FILE exec -T quintessence-gui bin/quintessence_elixir eval "QuintessenceElixir.Release.migrate()"

    print_success "Deployment completed successfully!"
}

# Post-deployment verification
verify_deployment() {
    print_step "Verifying deployment..."

    # Check if services are running
    if docker-compose -f $DOCKER_COMPOSE_FILE ps | grep -q "Up"; then
        print_success "Services are running"
    else
        print_error "Some services failed to start"
        docker-compose -f $DOCKER_COMPOSE_FILE logs
        exit 1
    fi

    # Test health endpoints
    sleep 10

    if curl -f http://localhost:4000/health &>/dev/null; then
        print_success "Backend health check passed"
    else
        print_warning "Backend health check failed"
    fi

    if curl -f http://localhost:8080 &>/dev/null; then
        print_success "Livebook GUI is accessible"
    else
        print_warning "Livebook GUI is not accessible"
    fi

    print_success "Deployment verification completed"
}

# Show deployment info
show_info() {
    echo ""
    echo -e "${BLUE}╔══════════════════════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${BLUE}║${NC} ${GREEN}🎯 DEPLOYMENT INFORMATION${NC} ${BLUE}║${NC}"
    echo -e "${BLUE}╚══════════════════════════════════════════════════════════════════════════════╝${NC}"
    echo ""
    echo -e "${GREEN}🌐 Access URLs:${NC}"
    echo "  • Livebook GUI: http://localhost:8080"
    echo "  • Backend API:  http://localhost:4000"
    echo "  • Grafana:      http://localhost:3000"
    echo "  • Prometheus:   http://localhost:9090"
    echo ""
    echo -e "${GREEN}🔧 Management Commands:${NC}"
    echo "  • View logs:    docker-compose -f $DOCKER_COMPOSE_FILE logs -f"
    echo "  • Stop:         docker-compose -f $DOCKER_COMPOSE_FILE down"
    echo "  • Restart:      docker-compose -f $DOCKER_COMPOSE_FILE restart"
    echo "  • Update:       docker-compose -f $DOCKER_COMPOSE_FILE pull && docker-compose -f $DOCKER_COMPOSE_FILE up -d"
    echo ""
    echo -e "${GREEN}📊 Monitoring:${NC}"
    echo "  • System metrics: http://localhost:3000 (admin/${GRAFANA_PASSWORD})"
    echo "  • Raw metrics:    http://localhost:9090"
    echo ""
    echo -e "${YELLOW}⚠️  Remember to:${NC}"
    echo "  • Change default passwords"
    echo "  • Set up SSL certificates for production"
    echo "  • Configure firewall rules"
    echo "  • Set up automated backups"
    echo "  • Monitor system resources"
}

# Rollback function
rollback() {
    print_warning "Rolling back deployment..."
    docker-compose -f $DOCKER_COMPOSE_FILE down
    print_warning "Rollback completed. Previous deployment stopped."
}

# Main execution
main() {
    print_header

    case "${1:-deploy}" in
        "check")
            check_prerequisites
            ;;
        "deploy")
            check_prerequisites
            pre_deployment_checks
            deploy "$2"
            verify_deployment
            show_info
            ;;
        "rollback")
            rollback
            ;;
        "info")
            show_info
            ;;
        "clean")
            print_step "Cleaning up..."
            docker-compose -f $DOCKER_COMPOSE_FILE down --rmi all --volumes --remove-orphans
            print_success "Cleanup completed"
            ;;
        *)
            echo "Usage: $0 [check|deploy|rollback|info|clean]"
            echo ""
            echo "Commands:"
            echo "  check    - Run prerequisite checks"
            echo "  deploy   - Deploy to production (default)"
            echo "  rollback - Rollback deployment"
            echo "  info     - Show deployment information"
            echo "  clean    - Clean up all containers and volumes"
            exit 1
            ;;
    esac
}

# Run main function with all arguments
main "$@"