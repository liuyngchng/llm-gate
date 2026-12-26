# llm-gate

通过 OpenAI 兼容的上游 API 使用 Anthropic 客户端（如 Claude Code）的轻量级 API 网关。

## 概览

本项目包含两个独立的 Go 服务，可搭配或单独使用：

| 服务 | 默认端口 | 描述 |
|---|---|---|
| **gate** (`llm-gate`) | 16001 | Anthropic ↔ OpenAI 协议适配器 — 接收 Anthropic Messages API 请求，转换为 OpenAI Chat Completions 请求，转发到上游，再将响应转换回来。 |
| **proxy** (`llm-proxy`) | 17001 | 透明 OpenAI API 代理 — 原样转发所有请求到上游，自动注入 API Key。 |

```
                        ┌──────────────┐
Claude Code ──Anthropic──▶   llm-gate   │
                        │   :16001     │──OpenAI──▶  上游 LLM API
OpenAI SDK  ──OpenAI────▶  llm-proxy   │
                        │   :17001     │──OpenAI──▶  (DeepSeek 等)
                        └──────────────┘
```

## 快速开始

### 1. 配置

两个服务可**共享同一个 `cfg.yml`**（sys 段使用不同的字段名以避免冲突）：

**gate/cfg.yml.template 示例（仅 gate）：**
```yaml
sys:
  name: LLM API Gate
  port: 16001
  log_file: logs/llm-gate.log

api:
  llm_api_uri: https://api.deepseek.com/v1
  llm_api_key: sk-xxx
  llm_model_name: deepseek-chat

generation:       # 可选，LLM 默认生成参数
  temperature: 0.7
  max_tokens: 4096
```

**proxy/cfg.yml.template 示例（gate + proxy 共享）：**
```yaml
sys:
  name: LLM API Services
  port: 16001                   # llm-gate 监听端口
  proxy_port: 17001             # llm-proxy 监听端口
  log_file: logs/llm-gate.log
  proxy_log_file: logs/llm-proxy.log

api:
  llm_api_uri: https://api.deepseek.com/v1
  llm_api_key: sk-xxx
  llm_model_name: deepseek-chat
```

### 2. 构建

**要求：** Go 1.24+

```bash
# gate
cd gate
go build -o llm-gate .

# proxy
cd proxy
go build -o llm-proxy .
```

交叉编译：

```bash
# Linux amd64
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o llm-gate-linux-amd64 ./gate
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -o llm-proxy-linux-amd64 ./proxy
```

### 3. 运行

```bash
# gate（默认端口 16001）
cd gate && go run .           # 或 ./llm-gate
./llm-gate --port 8080        # 自定义端口

# proxy（默认端口 17001）
cd proxy && go run .          # 或 ./llm-proxy
./llm-proxy --port 9090       # 自定义端口

# 自定义配置文件路径
LLM_GATE_CONFIG=/path/to/cfg.yml ./llm-gate
LLM_PROXY_CONFIG=/path/to/cfg.yml ./llm-proxy
```

## gate — API 端点

| 方法 | 路径 | 描述 |
|---|---|---|
| POST | `/v1/messages` | 创建消息（支持流式） |
| GET | `/v1/models` | 列出可用模型 |
| GET | `/v1/models/{model_id}` | 获取模型详情 |
| POST | `/v1/messages/count_tokens` | 估算 Token 数量 |
| GET | `/health` | 健康检查 |
| GET | `/` | 服务信息 |

### 配合 Claude Code 使用

```sh
export ANTHROPIC_BASE_URL=http://127.0.0.1:16001
export ANTHROPIC_AUTH_TOKEN=<cfg.yml 中的 llm_api_key>
export ANTHROPIC_MODEL=deepseek-chat
export ANTHROPIC_SMALL_FAST_MODEL=deepseek-chat
```

## proxy — API 端点

| 方法 | 路径 | 描述 |
|---|---|---|
| GET | `/health` | 健康检查 |
| GET | `/` | 服务信息 |
| ANY | `/*` | 原样转发到上游 |

### 配合 OpenAI SDK 使用

```python
from openai import OpenAI

client = OpenAI(
    base_url="http://127.0.0.1:17001/v1",
    api_key="anything",   # 不校验
)
```

## Docker 部署（仅 gate）

```bash
cd gate

# 构建
./deploy/build.sh

# 部署
./deploy/deploy.sh

# 一键构建 + 部署
./deploy/build.sh run

# 导出离线分发包
./deploy/delivery.sh
```

Docker 容器会自动挂载宿主机目录：

| 宿主机目录 | 容器目录 | 用途 |
|---|---|---|
| `apps/llm-gate/cfg/` | `/opt/app/cfg/` | 配置文件 |
| `apps/llm-gate/logs/` | `/opt/app/logs/` | 应用日志 |

## 项目结构

```
llm-gate/
├── gate/                     # Anthropic → OpenAI 协议适配器
│   ├── main.go               # 入口，HTTP 服务器 + 优雅退出
│   ├── config/config.go      # YAML 配置加载
│   ├── handler/
│   │   ├── middleware.go      # 认证 / CORS / JSON 工具
│   │   ├── messages.go        # POST /v1/messages（流式 + 非流式）
│   │   └── models.go          # 模型列表 / 健康检查 / 首页
│   ├── converter/
│   │   ├── anthropic_to_openai.go  # Anthropic → OpenAI 请求转换
│   │   ├── openai_to_anthropic.go  # OpenAI → Anthropic 响应转换
│   │   └── sse.go                  # OpenAI SSE → Anthropic SSE 流式转换
│   ├── deploy/                # 构建 & 部署脚本
│   ├── Dockerfile
│   └── cfg.yml.template
│
├── proxy/                     # OpenAI 透明代理
│   ├── main.go                # 入口，反向代理 + 优雅退出
│   ├── config/config.go       # YAML 配置加载
│   └── cfg.yml.template
│
└── README.md
```

详细文档见各子目录的 README：[gate/README.md](gate/README.md) | [proxy/README.md](proxy/README.md)