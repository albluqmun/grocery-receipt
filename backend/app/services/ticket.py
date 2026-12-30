import uuid

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import raiseload

from app.models.line_item import LineItem
from app.models.product import Product
from app.models.ticket import Ticket
from app.schemas.ticket import TicketCreate, TicketLineRead, TicketUpdate


async def create(db: AsyncSession, data: TicketCreate) -> Ticket:
    ticket = Ticket(**data.model_dump())
    db.add(ticket)
    await db.flush()
    return ticket


async def get_by_id(db: AsyncSession, ticket_id: uuid.UUID) -> Ticket | None:
    return await db.get(Ticket, ticket_id, options=[raiseload(Ticket.lines)])


async def get_lines(db: AsyncSession, ticket_id: uuid.UUID) -> list[TicketLineRead]:
    stmt = (
        select(
            LineItem.id,
            LineItem.product_id,
            Product.name.label("product_name"),
            LineItem.quantity,
            LineItem.unit_price,
            LineItem.line_total,
        )
        .join(Product, LineItem.product_id == Product.id)
        .where(LineItem.ticket_id == ticket_id)
        # The database collation is the C one: it would put "Á" after "Z" and "a" after "Z"
        .order_by(func.lower(func.unaccent(Product.name)), LineItem.id)
    )
    rows = (await db.execute(stmt)).all()
    return [TicketLineRead.model_validate(row) for row in rows]


async def get_list(db: AsyncSession, skip: int = 0, limit: int = 20) -> tuple[list[Ticket], int]:
    total = await db.scalar(select(func.count()).select_from(Ticket))
    stmt = (
        select(Ticket)
        .options(raiseload(Ticket.lines))
        .order_by(Ticket.date.desc(), Ticket.id)
        .offset(skip)
        .limit(limit)
    )
    result = await db.execute(stmt)
    return list(result.scalars().all()), total or 0


async def update(db: AsyncSession, ticket_id: uuid.UUID, data: TicketUpdate) -> Ticket | None:
    ticket = await db.get(Ticket, ticket_id)
    if not ticket:
        return None
    for field, value in data.model_dump(exclude_unset=True).items():
        setattr(ticket, field, value)
    await db.flush()
    await db.refresh(ticket)
    return ticket


async def delete(db: AsyncSession, ticket_id: uuid.UUID) -> bool:
    ticket = await db.get(Ticket, ticket_id)
    if not ticket:
        return False
    await db.delete(ticket)
    await db.flush()
    return True
