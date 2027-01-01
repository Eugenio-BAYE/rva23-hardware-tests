# Hardware tests of rva23-rust-bootstrap

This repository runs the tests of [rva23-rust-bootstrap](https://github.com/Eugenio-BAYE/rva23-rust-bootstrap) on a real RISC-V processor with RVA23. The board is a Milk-V Jupiter 2 of [Cloud-V](https://cloud-v.co).

The tests are in a separate repository because the application of Cloud-V needs the permission to administer the repository where it is installed. With this separation, it cannot change the project.

## Start a test

1. Open the page Actions, then the workflow `RVA23 hardware`.
2. Click `Run workflow`, and give a commit, a branch or a tag of `rva23-rust-bootstrap`.

The workflow only downloads this commit and runs `tests/hardware.sh`. The result must end with `ALL OK`.

## License

GNU General Public License, version 3 or later: see [`LICENSE`](LICENSE).
