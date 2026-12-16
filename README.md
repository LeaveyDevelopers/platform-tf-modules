# Platform Terraform modules

Reusable Google Cloud modules for Terraform 1.10 or later and the Google provider 8.x. Configure the provider and state backend in your root configuration.

| Module | Manages |
| --- | --- |
| [github-identity](gcp/github-identity) | GitHub Actions Workload Identity Federation, service accounts, and federated impersonation |
| [registry](gcp/registry) | A Docker Artifact Registry repository and repository IAM, including IAM on an existing repository |
| [bootstrap](gcp/bootstrap) | Project APIs, the Terraform state bucket and its IAM, plus optional billing budget and IAM |
| [secrets](gcp/secrets) | Secret Manager secrets and accessor IAM |

Pin each module to an exact release tag. For example, use this source for the registry module.

```hcl
source = "git::https://github.com/LeaveyDevelopers/platform-tf-modules.git//gcp/registry?ref=v2.0.0"
```

Releases use Semantic Versioning tags in the form `vX.Y.Z`. Published tags are immutable. Publish a new tag for every release and update consumers deliberately.

See [docs/adoption.md](docs/adoption.md) for the module calls and state moves for the two existing configurations.

## Upgrading

A consumer pinned to a tag keeps that version until its `ref` changes. To upgrade, change `?ref=` in the module source, run `terraform init -upgrade`, and review the plan before applying.

### From 1.x to 2.0

Version 2.0.0 requires the Google provider 8.x. Inputs, outputs, and resources are unchanged. Set the provider constraint of the root configuration to `~> 8.0` and change the `ref` of all its modules in the same change. Configurations that stay on the provider 7.x keep using `v1.0.1`.
