# Grove storefront

React, TypeScript and Tailwind CSS connect the six marketplace APIs. The local homewares collection uses generated product photos and disposable data. No real payments are taken.

## Run locally

Use Docker Desktop with Linux containers, Docker Compose, Node 22.12 or later and npm. From the repository root in PowerShell run

```powershell
Set-Location microservices
docker compose -p marketjourney -f compose.yaml -f compose.demo.yaml up -d --build
docker compose -p marketjourney -f compose.yaml -f compose.demo.yaml logs -f checks
```

When the log shows “Grove demo ready”, press Ctrl+C to stop following logs. Leave the containers running. From the same terminal run

```powershell
Set-Location ../frontend
npm.cmd ci
npm.cmd run dev
```

Open [Grove](http://127.0.0.1:5173). The development server proxies requests on loopback to ports 18790 through 18796. Stop this demo before running the standalone backend journey, which uses the same Compose project. Keep the demo on your own computer. It issues a local seller token to anyone who can reach its test session endpoint. Do not publish the Compose override or expose the Vite server.

The demo uses real FastAPI containers, disposable PostgreSQL, emulated AWS services and a test issuer. Nine starter listings use the generated photo grid. New uploads go to emulated S3. A single test account has shopping and selling privileges. The heart saves products in this browser. Search and sorting operate on the loaded catalog. Orders shows the latest 100 purchases.

Try adding a Cloud Mug to the bag and increasing its quantity. Place a test order, simulate approval or decline, then open Orders. In Sell, update the profile, add an image and listing, edit inventory or archive a product. Use only synthetic data.

## Test and stop

From frontend in a second terminal run `npm.cmd test` with Chrome installed. The tests create orders and listings. Start with fresh demo data. Playwright starts Vite automatically if needed. The GitHub Actions workflow uses Chromium.

To stop, press Ctrl+C in the Vite terminal, then run from frontend

```powershell
docker compose -p marketjourney -f ../microservices/compose.yaml -f ../microservices/compose.demo.yaml down
```

This removes the disposable environment including its data.

## AWS build

Copy .env.example to .env.production.local. Use the api, issuer and client values from the Terraform marketplace output. Leave VITE_SIMULATE_PAYMENTS=false outside disposable dev. When testing simulated payments in dev, also enable simulate_payments on the backend. VITE variables are public. Never put secrets or tokens in them.

Run `npm.cmd ci` and `npm.cmd run build` from frontend. Publish the contents of dist to the private site bucket, then refresh CloudFront's cached index. Production builds require an API and Cognito configuration and do not log in through the demo issuer. Users sign in before browsing. Only Cognito members of the sellers group can open Seller studio. Registration does not grant seller access.

The production storefront still needs verification against deployed Cognito, CloudFront, API Gateway and ECS. A payment provider, shipping, tax calculation and fulfillment are not included.
