# Resume: a containerised two-service app

NUTSOE 814 Assignment 2, Topic 4. A resume site made of two services, each in its own Docker container:

| Service | Folder | What it does |
|---|---|---|
| **web** | `web/` | Laravel app serving the resume page; the browser loads the data from the API |
| **api** | `api/` | Laravel API returning the profile as JSON (`/api/profile`), health check at `/up` |

## How it is deployed
- **Terraform** (`infra/`) creates everything in an empty resource group: Container Apps environment and two container apps, Azure Container Registry, Key Vault, a Managed Identity with its roles, Log Analytics, Application Insights, an availability test and an alert rule.
- **GitHub Actions** (`.github/workflows/deploy.yml`) builds both images on every pull request, and on every merge to `main` pushes them to the registry and runs `terraform apply`.
- **No secrets in the repo.** GitHub signs in to Azure with OIDC. The containers pull images and read Laravel's APP_KEY and the Application Insights connection string from Key Vault using a Managed Identity.
- `bootstrap/bootstrap.sh` is run once by hand to create the state storage, the empty resource group and the pipeline's identity.

## Run locally
```
cd api && composer install && cp .env.example .env && php artisan key:generate && php artisan serve --port=8001
cd web && composer install && cp .env.example .env && php artisan key:generate && php artisan serve --port=8000
```
