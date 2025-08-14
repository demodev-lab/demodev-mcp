from fastapi import FastAPI, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse
from contextlib import asynccontextmanager
from dotenv import load_dotenv
import os
import logging
from .mcp_server import mcp

# 환경 변수 로드
load_dotenv()

# 로깅 설정
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# MCP 앱 생성 (lifespan을 가져오기 위해 먼저 생성)
mcp_app = mcp.http_app(path="/sse")

@asynccontextmanager
async def lifespan(app: FastAPI):
    """Combined lifespan for FastAPI and MCP"""
    # Startup
    logger.info("MCP Outsourcing Server 시작")
    
    # 환경 변수 확인
    if not os.environ.get("NOTION_TOKEN"):
        logger.warning("NOTION_TOKEN이 설정되지 않았습니다.")
    if not os.environ.get("NOTION_DATABASE_ID"):
        logger.warning("NOTION_DATABASE_ID가 설정되지 않았습니다.")
    
    # MCP lifespan startup
    async with mcp_app.lifespan(app):
        yield
    # Shutdown
    logger.info("MCP Outsourcing Server 종료")

# FastAPI 앱 생성 (MCP lifespan 포함)
app = FastAPI(
    title="MCP Outsourcing Server",
    description="외주 의뢰 접수를 위한 MCP 서버",
    version="1.0.0",
    docs_url="/docs",
    redoc_url="/redoc",
    lifespan=lifespan
)

# CORS 미들웨어 설정
app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],  # 프로덕션에서는 특정 도메인만 허용
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)


@app.get("/")
async def root():
    """루트 엔드포인트"""
    return {
        "message": "MCP Outsourcing Server",
        "version": "1.0.0",
        "status": "running",
        "endpoints": {
            "mcp": "/mcp",
            "health": "/health",
            "docs": "/docs",
            "redoc": "/redoc"
        }
    }


@app.get("/health")
async def health_check():
    """헬스 체크 엔드포인트"""
    health_status = {
        "status": "healthy",
        "service": "MCP Outsourcing Server",
        "version": "1.0.0",
        "mcp_endpoint": "/mcp"
    }
    
    # Notion 연결 상태 확인
    try:
        if os.environ.get("NOTION_TOKEN") and os.environ.get("NOTION_DATABASE_ID"):
            health_status["notion_connected"] = True
        else:
            health_status["notion_connected"] = False
            health_status["warning"] = "Notion 환경 변수가 설정되지 않았습니다."
    except Exception as e:
        health_status["notion_connected"] = False
        health_status["error"] = str(e)
    
    return health_status


# MCP 서버 마운트
# MCP 앱은 이미 위에서 생성되었으므로 여기서는 마운트만 합니다
app.mount("/mcp", mcp_app)


# 에러 핸들러
@app.exception_handler(HTTPException)
async def http_exception_handler(request, exc):
    """HTTP 예외 처리"""
    return JSONResponse(
        status_code=exc.status_code,
        content={"error": exc.detail}
    )


@app.exception_handler(Exception)
async def general_exception_handler(request, exc):
    """일반 예외 처리"""
    logger.error(f"처리되지 않은 예외: {str(exc)}")
    return JSONResponse(
        status_code=500,
        content={"error": "내부 서버 오류가 발생했습니다."}
    )


if __name__ == "__main__":
    import uvicorn
    uvicorn.run(
        "app.main:app",
        host="0.0.0.0",
        port=8000,
        reload=True,
        log_level="info"
    )