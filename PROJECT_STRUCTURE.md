# Project Structure

Clean, organized directory layout for n8n + MCP + Ollama + 

## 📁 Directory Tree

```
n8n/
├── logs/                          # All application logs
│   ├── mcp_server.log            # MCP server logs
│   └── anthropic-monitor.log     # Monitoring logs (from cron)
│
├── .pids/                         # All process IDs
│   └── mcp_server.pid            # MCP server PID
│
├── anthropic-monitor/             # Cost tracking tool
│   ├── anthropic-monitor         # Main CLI entry point
│   ├── scripts/                  # Python/bash scripts
│   │   ├── track_usage.py
│   │   ├── monitor_usage.py
│   │   ├── check_anthropic_usage.sh
│   │   ├── setup_monitoring.sh
│   │   └── daily_summary.sh
│   ├── data/                     # Usage data
│   │   ├── usage_log.json       # API call history
│   │   └── alert_config.json    # Alert thresholds
│   ├── README.md
│   └── .gitignore
│
├── mcp_server.py                  # MCP server implementation
├── start.sh                       # Start all services
├── stop.sh                        # Stop all services
├── status.sh                      # Check service status
├── logs.sh                        # View logs
├── setup.sh                       # Initial setup
├── docker-compose.yml             # Docker services
├── .env                          # Environment variables
└── README.md                      # Main documentation
```

## 🎯 Key Improvements

### Centralized Logs
All logs in one place: `logs/`
- `logs/mcp_server.log` - MCP server output
- `logs/anthropic-monitor.log` - Monitoring cron output

### Centralized PIDs
All process IDs in one place: `.pids/`
- `.pids/mcp_server.pid` - MCP server process

### Organized Monitoring Tool
`anthropic-monitor/` is self-contained:
- Scripts in `scripts/`
- Data in `data/`

## 📝 Quick Access

```bash
# View all logs
ls -lh logs/

# View all PIDs
ls -lh .pids/

# View MCP logs
./logs.sh mcp

# Check service status
./status.sh
```

## 🔧 Scripts Updated

All scripts now use centralized directories:
- ✅ `start.sh` → writes to `logs/` and `.pids/`
- ✅ `stop.sh` → reads from `.pids/`
- ✅ `status.sh` → reads from `.pids/`
- ✅ `logs.sh` → reads from `logs/`

## 🎨 Benefits

1. **Clean root directory** - No scattered log/pid files
2. **Easy maintenance** - Everything in known locations
3. **Better .gitignore** - Ignore directories, not patterns
4. **Scalable** - Easy to add new services
5. **Professional** - Industry-standard structure

---

**Last Updated:** 2025-11-09
