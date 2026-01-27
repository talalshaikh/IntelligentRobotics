"""Database configuration and session management.

This module provides async SQLAlchemy engine and session factory
for PostgreSQL database connections using asyncpg driver.
"""

from collections.abc import AsyncGenerator

from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase

from tvmt5.config import get_settings


class Base(DeclarativeBase):
    """Base class for SQLAlchemy ORM models.

    All database models should inherit from this class to be included
    in migrations and database schema management.
    """

    pass


engine = create_async_engine(get_settings().database_url, echo=False)
async_session = async_sessionmaker(engine, class_=AsyncSession, expire_on_commit=False)


async def get_db() -> AsyncGenerator[AsyncSession, None]:
    """Dependency that provides async database sessions.

    Yields:
        AsyncSession: Database session for the request scope.

    Example:
        @app.get("/items")
        async def get_items(db: AsyncSession = Depends(get_db)):
            ...
    """
    async with async_session() as session:
        yield session
