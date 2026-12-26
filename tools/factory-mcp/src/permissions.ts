import fs from 'fs/promises';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// 权限配置文件路径
const CONFIG_DIR = path.join(process.env.HOME || '~', '.factory-mcp');
const PERMISSIONS_FILE = path.join(CONFIG_DIR, 'permissions.json');

// 权限级别
export enum PermissionLevel {
  ALLOW = 'allow',
  ASK = 'ask',
  NEVER = 'never',
}

// 权限配置
export interface PermissionConfig {
  readCode: PermissionLevel;
  writeCode: PermissionLevel;
  runTests: PermissionLevel;
  build: PermissionLevel;
  deploy: PermissionLevel;
  network: PermissionLevel;
  fileSystem: PermissionLevel;
}

// 默认权限
const DEFAULT_PERMISSIONS: PermissionConfig = {
  readCode: PermissionLevel.ALLOW,
  writeCode: PermissionLevel.ASK,
  runTests: PermissionLevel.ALLOW,
  build: PermissionLevel.ALLOW,
  deploy: PermissionLevel.NEVER,
  network: PermissionLevel.ASK,
  fileSystem: PermissionLevel.ASK,
};

// 工具到权限的映射
const TOOL_PERMISSION_MAP: Record<string, keyof PermissionConfig> = {
  list_modules: 'readCode',
  read_module: 'readCode',
  build: 'build',
  test: 'runTests',
  lint_deps: 'readCode',
  dependency_audit: 'readCode',
  workflow_status: 'readCode',
  get_permissions: 'readCode',
  update_permissions: 'writeCode',
  // 未来可能添加的工具
  create_module: 'writeCode',
  delete_module: 'writeCode',
  deploy: 'deploy',
  fetch_network: 'network',
};

export class PermissionManager {
  private permissions: PermissionConfig;
  private initialized = false;

  constructor() {
    this.permissions = { ...DEFAULT_PERMISSIONS };
  }

  // 初始化（加载配置）
  async init(): Promise<void> {
    if (this.initialized) return;

    try {
      await fs.mkdir(CONFIG_DIR, { recursive: true });
      const content = await fs.readFile(PERMISSIONS_FILE, 'utf-8');
      this.permissions = { ...DEFAULT_PERMISSIONS, ...JSON.parse(content) };
    } catch {
      // 文件不存在，使用默认配置
      await this.save();
    }

    this.initialized = true;
  }

  // 保存配置
  private async save(): Promise<void> {
    await fs.mkdir(CONFIG_DIR, { recursive: true });
    await fs.writeFile(PERMISSIONS_FILE, JSON.stringify(this.permissions, null, 2));
  }

  // 检查工具权限
  checkToolPermission(toolName: string): PermissionLevel {
    const permissionKey = TOOL_PERMISSION_MAP[toolName];
    if (!permissionKey) {
      return PermissionLevel.NEVER; // 未知工具默认禁止
    }
    return this.permissions[permissionKey];
  }

  // 请求工具权限
  async requestToolPermission(toolName: string): Promise<boolean> {
    await this.init();
    const level = this.checkToolPermission(toolName);

    switch (level) {
      case PermissionLevel.ALLOW:
        return true;
      case PermissionLevel.ASK:
        // 在实际使用中，这里应该显示确认对话框
        // 但在 MCP 服务器中，我们只能返回错误让用户手动确认
        console.error(`⚠️  Tool '${toolName}' requires permission. Please update permissions:`);
        console.error(`   Edit: ${PERMISSIONS_FILE}`);
        console.error(`   Set "${TOOL_PERMISSION_MAP[toolName]}": "allow"`);
        return false;
      case PermissionLevel.NEVER:
        console.error(`❌ Tool '${toolName}' is not allowed.`);
        return false;
    }
  }

  // 获取当前权限配置
  getPermissions(): PermissionConfig {
    return { ...this.permissions };
  }

  // 更新权限配置
  async updatePermissions(newPermissions: Partial<PermissionConfig>): Promise<void> {
    await this.init();
    this.permissions = { ...this.permissions, ...newPermissions };
    await this.save();
  }

  // 重置为默认配置
  async resetToDefaults(): Promise<void> {
    this.permissions = { ...DEFAULT_PERMISSIONS };
    await this.save();
  }

  // 获取权限配置文件路径
  getConfigPath(): string {
    return PERMISSIONS_FILE;
  }
}

// 全局单例
export const permissionManager = new PermissionManager();
