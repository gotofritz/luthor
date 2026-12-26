# This repository's settings. ./modules/repository has the rules every repository
# shares, and the default of each argument left out here.

module "luthor" {
  source = "./modules/repository"

  name        = "luthor"
  description = "An time management app loosely based on OmniFocus, but based on ALPEN rather than GTD"

  has_projects = true

  # The checks a pull request waits for, by job name. Rename a job here too, or
  # a pull request waits for a check that never reports.
  required_checks = [
    "make check-ci",
    "Conventional Commit title",
  ]
}
