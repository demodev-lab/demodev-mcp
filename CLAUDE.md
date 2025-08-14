# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

This is a FastAPI-based MCP (Model Context Protocol) server that enables AI assistants to receive outsourcing requests and automatically save them to a Notion database. The server is designed to be deployed on AWS EC2 with Cloudflare for SSL/DNS management.

## Development Commands

### Local Development

```bash
# Install dependencies using UV package manager
uv sync

# Run development server with auto-reload
uv run uvicorn app.main:app --reload

# Run server on specific port
uv run uvicorn app.main:app --host 0.0.0.0 --port 8000

# Format code
uv run black app/
uv run isort app/

# Run tests (when implemented)
uv run pytest
uv run pytest tests/test_specific.py -v  # Run specific test
```

### Deployment

```bash
# Deploy to EC2 (from local machine)
scp -r . ubuntu@ec2-ip:/home/ubuntu/demodev-mcp
ssh ubuntu@ec2-ip "cd demodev-mcp && bash deploy/setup_ec2.sh"

# On EC2: Service management
sudo systemctl start mcp-server
sudo systemctl stop mcp-server
sudo systemctl restart mcp-server
sudo systemctl status mcp-server

# View logs
sudo journalctl -u mcp-server -f
tail -f /var/log/nginx/mcp.access.log
```

## Architecture

### Core Components

1. **MCP Server (`app/mcp_server.py`)**

   - Implements FastMCP framework to expose tools to AI assistants
   - Two main tools: `submit_outsourcing_request` and `get_outsourcing_info`
   - Uses singleton pattern for Notion service instance
   - Handles all MCP protocol communication

2. **FastAPI Application (`app/main.py`)**

   - Mounts MCP server at `/mcp` endpoint
   - Provides health check at `/health`
   - CORS middleware configured for cross-origin requests
   - Auto-generated docs at `/docs` and `/redoc`

3. **Notion Integration (`app/services/notion.py`)**
   - Manages connection to Notion API
   - Creates database entries with outsourcing request data
   - Required fields: 서비스명 (Title), 이름 (Text), 연락처 (Phone), 이메일 (Email), 예산 (Text)

### Data Flow

```
AI Assistant → MCP Protocol → FastAPI Server → Notion Service → Notion Database
                                     ↓
                              Response with page_id
```

### Environment Configuration

- **Required**: `NOTION_TOKEN`, `NOTION_DATABASE_ID`
- Loaded from `.env` file using python-dotenv
- Must configure Notion Integration with Read, Update, Insert capabilities

### Deployment Architecture

- **EC2**: Ubuntu 22.04 with UV package manager
- **Process Manager**: systemd service (`mcp-server.service`)
- **Reverse Proxy**: Nginx with SSL termination
- **SSL**: Cloudflare Origin Certificate
- **DNS**: Cloudflare A record (mcp.demodev.io → EC2 IP)

## Key Implementation Details

- **Async Handling**: MCP tools are async but Notion client is sync (no await needed)
- **Error Handling**: Try-catch blocks return structured `OutsourcingResponse` objects
- **Logging**: Configured at INFO level for both FastAPI and MCP components
- **Security**: CORS configured (should restrict origins in production)
- **MCP Mounting**: Uses `mcp.get_app()` to mount FastMCP application

## Git Conventions

Branch naming: `type/[branch/]description[-#issue]`

- Types: feat, fix, docs, style, refactor, test, chore
- Example: `feat/notion-integration-#123`

Commit messages follow Conventional Commits format.

## Development Rules

Referenced from `.cursor/rules/`:

- Use Gemini CLI (`gemini -p`) for analyzing large codebases
- Follow TDD and Tidy First principles when implementing new features
- GitFlow branching strategy with conventional commit messages

<rules>
The following rules should be considered foundational. Make sure you're familiar with them before working on this project:
@.cursor/rules/common/cursor-rules.mdc
@.cursor/rules/common/self-improve.mdc
@.cursor/rules/common/vibe-coding.mdc

When analyzing large codebases or multiple files that might exceed context limits, use the Gemini CLI with its massive context window. Use `gemini -p` to leverage Google Gemini's large context capacity.:
@.cursor/rules/common/gemini-cli.mdc

Git convention defining branch naming, commit message format, and issue labeling based on GitFlow and Conventional Commits.:
@.cursor/rules/common/git-convention.mdc

Guidelines for writing tests and implementing code following TDD and Tidy First principles.:
@.cursor/rules/common/tdd.mdc
</rules>
