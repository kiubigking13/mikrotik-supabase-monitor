# Upload This Project to GitHub (Browser Method)

This guide explains how to upload the project to GitHub using a web browser. You do not need to install Git or use command-line commands.

## Before you start

1. Download the project ZIP file to your computer.
2. Right-click the ZIP file and select **Extract All**.
3. Open the extracted project folder. You should see `README.md` and folders such as `supabase`, `routeros`, `scripts`, `sql`, and `docs`.
4. Do not add real credentials to any file. The repository files must contain placeholders only.

## Part 1: Create a GitHub repository

1. Go to [github.com](https://github.com) and sign in. Create an account first if you do not have one.
2. Click the **+** icon in the upper-right corner and select **New repository**, or open the [new repository page](https://github.com/new).
3. Enter `mikrotik-supabase-monitor` as the **Repository name**.
4. Use this description: `MikroTik RouterOS to Supabase heartbeat monitoring`.
5. Choose **Private** while you review the project. You can change the visibility later if you decide to publish it.
6. Leave **Add a README file**, **Add .gitignore**, and **Choose a license** unchecked. This project already includes a README and `.gitignore`.
7. Click **Create repository**.

## Part 2: Upload the project files and folders

1. In the new repository, select **Add file → Upload files**. If the repository is empty and the button is not visible, use the repository's **upload** page or open `https://github.com/USERNAME/REPOSITORY/upload/main` after replacing the placeholders with your GitHub username and repository name.
2. In Windows File Explorer, open the extracted project folder—the folder that contains `README.md`.
3. Select the contents of that folder with `Ctrl + A`. Do not select or upload the ZIP file itself.
4. Drag the selected files and folders into the GitHub upload area in your browser.
5. Check the file list before committing. `README.md` must be at the repository root, not inside an extra nested folder. You should also see `.github`, `supabase`, `routeros`, `scripts`, `sql`, and `docs`.
6. If your browser does not upload folders correctly, upload the folders separately on the same page or use GitHub Desktop. The browser upload interface has file-count and file-size limits; consult GitHub's current documentation if an upload is rejected.
7. In **Commit changes**, use this message: `Add initial MikroTik Supabase Monitor project`.
8. Select **Commit directly to the main branch** and click **Commit changes**.

## Part 3: Verify the upload

The repository home page should show a structure similar to this:

```text
mikrotik-supabase-monitor/
├── .github/
├── docs/
├── routeros/
├── scripts/
├── sql/
├── supabase/
├── CHANGELOG.md
├── CONTRIBUTING.md
├── README.md
└── SECURITY.md
```

If GitHub displays the project README on the repository home page and the folders appear at the root, the upload structure is correct.

## Important notes

- Extract the ZIP before uploading. Do not upload the ZIP as the only repository file.
- GitHub stores the source code. Uploading the files does not deploy anything to MikroTik or Supabase.
- For later updates, upload the changed files through **Add file → Upload files** and create a new commit.
- Keep the repository private until you have reviewed the project and its security settings.
- Never upload a configured `.rsc` file containing a real device token, database password, or Supabase Secret key.

## Official GitHub documentation

- [Creating a new repository](https://docs.github.com/en/repositories/creating-and-managing-repositories/creating-a-new-repository)
- [Adding a file to a repository](https://docs.github.com/en/repositories/working-with-files/managing-files/adding-a-file-to-a-repository)
