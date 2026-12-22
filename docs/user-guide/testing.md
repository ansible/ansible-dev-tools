# Testing a user-facing role within a collection

## Molecule

To set up molecule, create a new directory in your collection called
extensions, and inside that directory, run `molecule init scenario` to create
the default scenario.

```shell
mkdir extensions
cd extensions
molecule init scenario
```

Update molecule.yml to know where the collection path is

```yaml
provisioner:
  name: ansible
  config_options:
    defaults:
      collections_path: ${ANSIBLE_COLLECTIONS_PATH}
```

And set the collection path in the shell

```shell
export ANSIBLE_COLLECTIONS_PATH=/home/user/working/collections
```

Note that this should be the root `collections` directory, not the
`ansible_collections` directory inside it. We set this to an environment
variable so that the collection can be moved without having to update hardcoded
directories inside the collection later.

Finally, update converge.yml to include a role from your collection:

```yaml
---
- name: Include a role from a collection
  hosts: localhost
  gather_facts: false
  tasks:
    - name: Testing role
      ansible.builtin.include_role:
        name: foo.bar.my_role
        tasks_from: main.yml
```

or a playbook:

```yaml
---
- name: Include a playbook from a collection
  ansible.builtin.import_playbook: foo.bar.my_playbook
```

This tells molecule what to run for the test. You can now run it with
`molecule test`.

## Collection unit tests with pytest

Add `pytest` to your collection's `test-requirements.txt`. From the collection
root, use Ansible Development Environment (ADE) to install the collection in
editable mode with its test dependencies, then run pytest in that environment.

```shell
ade install -e '.[test]' --venv .venv --no-seed
.venv/bin/python -m pytest tests/unit
```

## Migrating from pytest-ansible

ADT has removed `pytest-ansible` ahead of its [planned December 2026 end of life].
If your unit tests relied on `--ansible-unit-inject-only`, switch to the ADE
workflow above and remove the flag from your test commands. tox-ansible 26.11.1
and later set up collection paths in their generated test environments.

If your tests used the `molecule_scenario` fixture, run `molecule test --all`
from the collection root or use the Molecule test type in tox-ansible.
See the [upstream migration guide] for replacements for inventory and module
fixtures. Update your collection's test requirements and CI after migrating.

## tox-ansible

tox-ansible automates the running of your pytest tests on many different Python
and Ansible versions.

To start, create an empty tox-ansible.ini in your collection root:

```shell
touch tox-ansible.ini
```

This will be the configuration file for tox-ansible. We always start with an
empty file to avoid unintentionally overriding tox-ansible environment
configurations.

```shell title="List generated environments" hl_lines="1"
tox list --ansible -c tox-ansible.ini
default environments:
...
integration-py3.11-2.14      -> Integration tests using ansible-core 2.16 and python 3.12
integration-py3.11-devel     -> Integration tests using ansible-core devel and python 3.12
integration-py3.11-milestone -> Integration tests using ansible-core milestone and python 3.12
...
sanity-py3.11-2.14           -> Sanity tests using ansible-core 2.16 and python 3.12
sanity-py3.11-devel          -> Sanity tests using ansible-core devel and python 3.12
sanity-py3.11-milestone      -> Sanity tests using ansible-core milestone and python 3.12
...
unit-py3.11-2.14             -> Unit tests using ansible-core 2.16 and python 3.12
unit-py3.11-devel            -> Unit tests using ansible-core devel and python 3.12
unit-py3.11-milestone        -> Unit tests using ansible-core milestone and python 3.12
```

This is limited to supported combinations, so tests may be run on Python 3.8
with `ansible-core` 2.12, but not with `ansible-core` 2.14. Versions of
ansible-core can be configured to be skipped via config file:

```ini title="tox-ansible.ini"
[ansible]
skip =
    2.9
    devel
```

This will avoid running tests with either of ansible-core 2.9 or devel.

Refer to the [tox-ansible documentation] to see more options.

[planned December 2026 end of life]: https://forum.ansible.com/t/testing-ansible-content-with-plain-pytest-pytest-ansible-plugin-end-of-life-in-december-2026/46881
[upstream migration guide]: https://github.com/ansible/pytest-ansible#where-to-go-next
[tox-ansible documentation]: https://docs.ansible.com/projects/tox-ansible/
