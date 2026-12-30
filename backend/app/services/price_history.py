import uuid

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.models.line_item import LineItem
from app.models.supermarket import Supermarket
from app.models.ticket import Ticket
from app.schemas.price_history import PriceHistoryEntry


async def get_history(db: AsyncSession, product_id: uuid.UUID) -> list[PriceHistoryEntry]:
    stmt = (
        select(
            LineItem.ticket_id,
            Ticket.date,
            Supermarket.name,
            Supermarket.locality,
            LineItem.unit_price,
        )
        .join(Ticket, LineItem.ticket_id == Ticket.id)
        .join(Supermarket, Ticket.supermarket_id == Supermarket.id)
        .where(LineItem.product_id == product_id)
        .order_by(Ticket.date.desc(), Ticket.created_at.desc(), LineItem.id)
    )
    rows = (await db.execute(stmt)).all()
    return [
        PriceHistoryEntry(
            ticket_id=row.ticket_id,
            date=row.date,
            supermarket_name=row.name,
            supermarket_locality=row.locality,
            unit_price=row.unit_price,
        )
        for row in rows
    ]
