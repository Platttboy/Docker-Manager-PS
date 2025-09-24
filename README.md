# Docker-Manager-PS
 EN: A user-friendly GUI built with PowerShell to simplify Docker container management and Conda environment synchronization on Windows. CN: 一款基于 PowerShell 的用户友好型 GUI，旨在简化 Windows 平台下的 Docker 容器管理与 Conda 环境同步。

## 🇬🇧 English

A user-friendly GUI application built with PowerShell to manage Docker containers, images, and synchronize Conda environments, simplifying the workflow for developers.

---

<a name="chinese"></a>

## 🇨🇳 中文

一个基于 PowerShell 构建的用户友好图形化（GUI）应用程序，用于管理 Docker 容器、镜像和同步 Conda 环境，旨在简化开发者的工作流程。



## ✨ Features / 功能特性

<a name="features-en"></a>

### English

*   ** centralized Management**: Set a root directory to store all image backups and environment files.
*   **Image Management**: Easily list, refresh, import from `.tar`, and back up local Docker images.
*   **Container Control**: Run, start, stop, and forcefully remove containers with a simple click. The application intelligently remembers the last used container name for each image.
*   **Conda Environment Sync**:
    *   Automatically detect and list Conda environments inside a running container.
    *   Export any Conda environment to a `.yml` file with a single click.
    *   Update a container's environment using a local `.yml` file.
    *   **Smart Validation**: It checks if the environment name in the `.yml` file matches the target environment in the UI before updating, preventing common mistakes.
*   **Persistent Configuration**: All settings, including the root path and image-container associations, are automatically saved to an `app_config.json` file.
*   **Real-time Logging**: A detailed log panel shows the status and output of every command, making troubleshooting easy.

<a name="features-cn"></a>

### 中文

*   **集中式管理**: 设置一个根目录，用于存放所有的镜像备份和环境文件。
*   **镜像管理**: 轻松地列出、刷新、从 `.tar` 文件导入以及备份本地的 Docker 镜像。
*   **容器控制**: 只需点击一下，即可运行、启动、停止和强制删除容器。应用会智能地记住每个镜像上次使用的容器名称。
*   **Conda 环境同步**:
    *   自动检测并列出运行中容器内的 Conda 环境。
    *   一键将任何 Conda 环境导出为 `.yml` 文件。
    *   使用本地的 `.yml` 文件来更新容器内的环境。
    *   **智能验证**: 在更新前，它会检查 `.yml` 文件中的环境名称是否与界面中选择的目标环境相匹配，有效防止误操作。
*   **持久化配置**: 包括根目录、镜像与容器的关联等所有设置，都会自动保存到一个 `app_config.json` 文件中。
*   **实时日志**: 一个详细的日志面板会显示每个命令的状态和输出，让追踪和排错变得简单。

---

##  MPrerequisites / 系统需求

*   **PowerShell**: Version 5.1 or higher.
*   **Docker**: Docker Desktop must be installed and running.
*   **Operating System**: Windows (as it relies on Windows Forms for the GUI).

---

## 🚀 Getting Started / 如何使用

1.  **Download the Script**
    Clone this repository or download the `DockerManager.ps1` script directly.
    ```bash
    git clone [Your-Repository-URL]
    ```

2.  **Navigate to the Directory**
    Open a PowerShell terminal and navigate to the folder where you saved the script.
    ```powershell
    cd path\to\your\script
    ```

3.  **Set Execution Policy (if needed)**
    If you haven't run PowerShell scripts before, you may need to bypass the execution policy for the current session. This is a safe, temporary change.
    ```powershell
    Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
    ```

4.  **Run the Application**
    Execute the script, and the GUI will launch.
    ```powershell
    ./DockerManager.ps1
    ```

5.  **Follow the Workflow**
    *   **Step 1 (Setup)**: Click "选择根目录..." (Select Root Directory...) to choose a folder for backups.
    *   **Step 2 (Image Source)**: Select an image from the dropdown. Use "刷新" (Refresh) if needed.
    *   **Step 3 (Container Control)**: Assign a name and manage your container.
    *   **Step 4 (Environment Sync)**: If the container is running, manage your Conda environments.

---

## 🛠️ How It Works / 工作原理

This application acts as a front-end for the Docker and Conda command-line interfaces.

*   **GUI**: The graphical interface is built using PowerShell's native integration with the .NET `System.Windows.Forms` library.
*   **Backend Logic**: All operations (like `docker run`, `conda env export`) are executed as standard shell commands in the background.
*   **Configuration**: The `app_config.json` file is created in the same directory as the script to store state. You can safely delete it to reset the application's configuration.

---


## 📜 License / 许可证

This project is licensed under the MIT License. See the [LICENSE](LICENSE) file for details.

