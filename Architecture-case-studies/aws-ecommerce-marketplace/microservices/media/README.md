# Product media API

A member of the Cognito sellers group uploads a single PNG or JPEG with POST /media. Send raw binary content with the matching Content-Type and a Bearer access token. The endpoint accepts static images up to 4 MiB and 12 million pixels. It applies orientation, resizes the longest edge to at most 1600 pixels and encodes a new JPEG. Transparent areas become opaque. Multipart forms and SVG are unsupported.

The response includes seller_id, image_id, width, height and a relative URL. Pass the image_id to Catalog when creating or replacing the listing. Storefront clients use GET /media/{seller_id}/{image_id} with an access token. Every authenticated user who knows the URL can see that product image. Use this service only for storefront content.

S3 keys follow uploads/{seller_id}/{image_id}.jpg. The configured Lambda writes object metadata under metadata/. Files stay private in S3. Uploading does not automatically attach an image to a product or remove older files. GET /health checks the application process. Verify bucket access separately.

The stack supplies MEDIA_BUCKET and task role permissions. This service also runs in lightweight dev. The [integration suite](../README.md) uses emulated S3 and invokes the metadata handler directly with a representative notification.
