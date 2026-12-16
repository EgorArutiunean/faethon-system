# PRD: Files and file links — NestJS + PostgreSQL rewrite

Status: draft. See the [data model diagram and legend](images/files-and-links-data-model.png).

## Goal

Provide a shared file library for product images and documents, order attachments,
and other files. A product or order can have several files, and the same uploaded
file can be reused by several records. The library shows files and their links.

## Structure

Each file gets an FL code under the [entity code standard](entity-codes-standard.md).

```mermaid
erDiagram
    files ||--o{ file_links : has

    files {
        bigint id PK
        text code UK
        text file_name
        text mime_type
        bigint size_bytes
        text uri
        bigint uploaded_by_user_id FK
        timestamptz created_at
        timestamptz updated_at
    }

    file_links {
        bigint id PK
        bigint file_id FK
        text entity_type
        bigint entity_id
        boolean is_primary "product image"
        integer sort_order "product image"
    }
```

`files` stores file details. `uri` identifies the file's storage location;
it is separate from `id`, so the file can retain its identity if its location
changes. The file content is stored outside the database. `mime_type` describes
the format, for example `image/jpeg` or `application/pdf`.
`uploaded_by_user_id` identifies the uploader for unlinked-file visibility.

`file_links` associates a file with a record. `file_id` references `files.id`;
`entity_type` identifies the kind of record, such as a product or order, and
`entity_id` identifies that record. One file can have multiple links.

The application checks that a linked record exists. A generic `entity_type` and
`entity_id` cannot use an ordinary foreign key to reference different tables.
How links are maintained when a record is removed remains to be decided.

For product images, `is_primary` and `sort_order` apply to the link, so the
same image can have a different role and position for each product. At most one
image link is primary for a product. Lower `sort_order` values appear first.
When no primary image is selected, display the first image by sort order.

## Permissions

Follow the [permissions standard](permissions-standard.md). `files.create`
allows uploads; `files.read` permits access subject to the rules below.
`files.update` allows file metadata changes. Administrators have all supported
permissions; directors, managers, and accountants can read and upload files;
warehouse staff and drivers can read them. Linking or unlinking a visible file
requires `files.read` and update permission for the target record. File deletion
is unavailable in the first version.

Users with `files.read` can see and download a file if they can read at least
one record linked to it. Do not expose inaccessible linked records or their link
metadata. Attaching a file to a record makes it available to its eligible
readers, even if the file is also linked to a restricted record. An unlinked
file is visible only to its uploader and administrators with `files.read`;
when the final link is removed, this unlinked rule applies again.

### Examples

- A warehouse worker can open a product image also linked to a restricted order.
  The order and its link are not shown to that worker.
- An accountant uploads a receipt. While it has no links, the accountant and
  administrators with `files.read` can access it; a driver cannot.
- A manager can link a visible image to a product using `files.read` and
  `products.update`. An accountant cannot link it to the product without
  `products.update`, even though the accountant can upload files.
- A user with `files.read` cannot open a linked file if they cannot read any of
  its linked records. Removing its last link applies the unlinked-file rule.

The NestJS backend will provide a storage interface, with Google Drive as the
intended first provider. Drive account and access setup remain to be decided.
The application will allow a defined list of file types and use a configurable
file-size limit. The initial allowed types are JPEG, PNG, PDF and Word documents
(`.doc` and `.docx`), with a maximum of 2 MB per file. Administrators manage
the limit in megabytes; the application converts it to bytes internally for
validation. See the [settings PRD](settings-prd.md). The precise conversion
factor remains open.

## Unlinking and deletion

- The first version allows an authorized user to remove a file's link to a record.
- Unlinking leaves the file in the library and storage, including when no links remain. Other links are unchanged.
- The first version does not provide file deletion. Consider a separate interface later for deleting individual files or batches; its rules and permissions remain to be decided.
- When a product or order is physically deleted, remove its links but keep the files. Deactivation keeps the links.

## Open questions

- Define defaults and a tie-breaker for images with the same `sort_order`.
- Define the megabyte-to-byte conversion factor and upload validation.
- Confirm Google Drive account and access setup, and supported URI schemes.
