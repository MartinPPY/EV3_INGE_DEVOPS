from contextlib import asynccontextmanager
from decimal import Decimal
import logging

from fastapi import Depends, FastAPI, HTTPException, Query, Response, status
import httpx
from sqlalchemy import select, text
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from app.config import settings
from app.database import engine, get_db, init_db
from app.models import Order, OrderStatus
from app.schemas import OrderCreate, OrderResponse, OrderStatusUpdate

logging.basicConfig(level=logging.INFO)
logger = logging.getLogger(__name__)


@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    yield
    engine.dispose()


app = FastAPI(
    title="Orders Service",
    version="1.0.0",
    lifespan=lifespan,
)


def _extract_error_detail(response: httpx.Response, fallback: str) -> str:
    try:
        data = response.json()
        if isinstance(data, dict) and "detail" in data:
            return str(data["detail"])
    except ValueError:
        pass
    return fallback


@app.get("/health", tags=["Health"])
def health_check(db: Session = Depends(get_db)):
    try:
        db.execute(text("SELECT 1"))
    except SQLAlchemyError as exc:
        logger.error("Health check database query failed: %s", exc)
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Database connection error",
        ) from exc
    return {
        "status": "ok",
        "service": settings.SERVICE_NAME,
        "database": "connected",
    }


@app.post(
    "/orders",
    response_model=OrderResponse,
    status_code=status.HTTP_201_CREATED,
    tags=["Orders"],
)
def create_order(payload: OrderCreate, db: Session = Depends(get_db)):
    product_url = f"{settings.PRODUCTS_SERVICE_URL}/products/{payload.product_id}"
    stock_url = f"{product_url}/stock"

    with httpx.Client(timeout=settings.HTTP_TIMEOUT) as client:
        # 1. Fetch product details from products-service
        try:
            product_resp = client.get(product_url)
        except httpx.RequestError as exc:
            logger.error("Failed to reach products-service at %s: %s", product_url, exc)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Products service is unavailable",
            ) from exc

        if product_resp.status_code == status.HTTP_404_NOT_FOUND:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Product {payload.product_id} not found",
            )
        if product_resp.status_code != status.HTTP_200_OK:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=_extract_error_detail(
                    product_resp, "Unexpected error from products-service"
                ),
            )

        product_data = product_resp.json()
        product_name = str(product_data["name"])
        unit_price = Decimal(str(product_data["price"]))

        # 2. Deduct stock in products-service
        try:
            stock_resp = client.patch(stock_url, json={"delta": -payload.quantity})
        except httpx.RequestError as exc:
            logger.error("Failed to adjust stock at %s: %s", stock_url, exc)
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail="Products service is unavailable while adjusting stock",
            ) from exc

        if stock_resp.status_code == status.HTTP_404_NOT_FOUND:
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail=f"Product {payload.product_id} not found",
            )
        if stock_resp.status_code == status.HTTP_409_CONFLICT:
            raise HTTPException(
                status_code=status.HTTP_409_CONFLICT,
                detail=_extract_error_detail(stock_resp, "Insufficient stock"),
            )
        if stock_resp.status_code != status.HTTP_200_OK:
            raise HTTPException(
                status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
                detail=_extract_error_detail(
                    stock_resp, "Failed to reserve product stock"
                ),
            )

        # 3. Persist order in PostgreSQL; compensate stock if DB write fails
        total_price = (unit_price * payload.quantity).quantize(Decimal("0.01"))
        order = Order(
            customer_name=payload.customer_name,
            product_id=payload.product_id,
            product_name=product_name,
            unit_price=unit_price,
            quantity=payload.quantity,
            total_price=total_price,
            status=OrderStatus.PENDING.value,
        )
        try:
            db.add(order)
            db.commit()
            db.refresh(order)
        except Exception as exc:
            db.rollback()
            logger.error(
                "Order persistence failed after stock deduction; compensating stock (+%d) for product %d: %s",
                payload.quantity,
                payload.product_id,
                exc,
            )
            try:
                comp_resp = client.patch(stock_url, json={"delta": payload.quantity})
                if comp_resp.status_code != status.HTTP_200_OK:
                    logger.error(
                        "Stock compensation returned status %d for product %d: %s",
                        comp_resp.status_code,
                        payload.product_id,
                        comp_resp.text,
                    )
            except httpx.RequestError as comp_exc:
                logger.error(
                    "Stock compensation request failed for product %d: %s",
                    payload.product_id,
                    comp_exc,
                )
            raise HTTPException(
                status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
                detail="Failed to save order; stock deduction has been compensated",
            ) from exc

    return order


@app.get("/orders", response_model=list[OrderResponse], tags=["Orders"])
def list_orders(
    skip: int = Query(default=0, ge=0),
    limit: int = Query(default=100, ge=1, le=500),
    db: Session = Depends(get_db),
):
    stmt = select(Order).order_by(Order.id).offset(skip).limit(limit)
    return list(db.scalars(stmt).all())


@app.get("/orders/{order_id}", response_model=OrderResponse, tags=["Orders"])
def get_order(order_id: int, db: Session = Depends(get_db)):
    order = db.get(Order, order_id)
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found",
        )
    return order


@app.patch("/orders/{order_id}/status", response_model=OrderResponse, tags=["Orders"])
def update_order_status(
    order_id: int,
    payload: OrderStatusUpdate,
    db: Session = Depends(get_db),
):
    order = db.get(Order, order_id)
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found",
        )
    order.status = payload.status.value
    db.commit()
    db.refresh(order)
    return order


@app.delete(
    "/orders/{order_id}",
    status_code=status.HTTP_204_NO_CONTENT,
    tags=["Orders"],
)
def delete_order(order_id: int, db: Session = Depends(get_db)):
    order = db.get(Order, order_id)
    if order is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail=f"Order {order_id} not found",
        )
    db.delete(order)
    db.commit()
    return Response(status_code=status.HTTP_204_NO_CONTENT)
