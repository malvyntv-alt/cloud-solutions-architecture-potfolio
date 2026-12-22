locals {
  paths = {
    alb        = { source = "link", target = "alb", port = var.tls ? 443 : 80 }
    app        = { source = "alb", target = "app", port = 8080 }
    proxy      = { source = "app", target = "proxy", port = 5432 }
    db         = { source = "proxy", target = "db", port = 5432 }
    cache      = { source = "app", target = "cache", port = 6379 }
    cache_read = { source = "app", target = "cache", port = 6380 }
  }
}
