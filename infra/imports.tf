# What the repository already had on GitHub, adopted into Terraform's state by
# the first apply. After that, these blocks do nothing and can go.

import {
  to = module.luthor.github_repository.this
  id = "luthor"
}

import {
  to = module.luthor.github_branch_default.this
  id = "luthor"
}

import {
  to = module.luthor.github_repository_ruleset.default_branch
  id = "luthor:25283934"
}
