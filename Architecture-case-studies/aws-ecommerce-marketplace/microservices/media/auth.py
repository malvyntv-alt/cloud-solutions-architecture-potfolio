import os
from functools import lru_cache
from uuid import UUID

import jwt
from fastapi import Depends, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

bearer = HTTPBearer()


@lru_cache
def keys(issuer: str):
    return jwt.PyJWKClient(issuer + "/.well-known/jwks.json", timeout=4)


def identity(token: HTTPAuthorizationCredentials = Depends(bearer)):
    issuer = os.environ["COGNITO_ISSUER"]
    try:
        key = keys(issuer).get_signing_key_from_jwt(token.credentials).key
        claims = jwt.decode(
            token.credentials, key, algorithms=["RS256"], issuer=issuer,
            options={"require": ["sub", "exp", "iat", "client_id", "token_use"],
                     "verify_aud": False},
        )
        # Cognito access tokens identify the app client through client_id.
        if claims["token_use"] != "access" or claims["client_id"] != os.environ["COGNITO_CLIENT_ID"]:
            raise ValueError
        UUID(claims["sub"])
        return claims
    except jwt.PyJWKClientConnectionError:
        raise HTTPException(503, "Identity provider unavailable") from None
    except (jwt.PyJWTError, ValueError, TypeError, AttributeError):
        raise HTTPException(401, "Invalid access token") from None


def seller(claims=Depends(identity)) -> UUID:
    groups = claims.get("cognito:groups", [])
    if not isinstance(groups, list) or "sellers" not in groups:
        raise HTTPException(403, "Seller membership required")
    return UUID(claims["sub"])
