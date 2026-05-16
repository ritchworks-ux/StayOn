class DatabaseSchema {
  DatabaseSchema._();

  static const int version = 3;
  static const String databaseName = 'stayon.db';

  static const List<String> createStatements = [
    '''
    CREATE TABLE IF NOT EXISTS categories (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      icon TEXT NOT NULL,
      color TEXT NOT NULL,
      isDefault INTEGER NOT NULL DEFAULT 0
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS family_members (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      role TEXT NOT NULL,
      avatarColor TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      email TEXT,
      inviteStatus TEXT DEFAULT 'active'
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS items (
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      categoryId TEXT NOT NULL,
      assignedPersonId TEXT,
      type TEXT NOT NULL,
      date TEXT NOT NULL,
      reminderOffsets TEXT NOT NULL,
      notes TEXT,
      price REAL,
      status TEXT NOT NULL,
      isRecurring INTEGER NOT NULL DEFAULT 0,
      recurringInterval TEXT,
      createdAt TEXT NOT NULL,
      updatedAt TEXT NOT NULL,
      archivedAt TEXT,
      FOREIGN KEY(categoryId) REFERENCES categories(id),
      FOREIGN KEY(assignedPersonId) REFERENCES family_members(id)
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS attachments (
      id TEXT PRIMARY KEY,
      itemId TEXT NOT NULL,
      fileName TEXT NOT NULL,
      fileUri TEXT NOT NULL,
      fileType TEXT NOT NULL,
      fileSize INTEGER,
      createdAt TEXT NOT NULL,
      FOREIGN KEY(itemId) REFERENCES items(id) ON DELETE CASCADE
    )
    ''',
    '''
    CREATE TABLE IF NOT EXISTS reminders (
      id TEXT PRIMARY KEY,
      itemId TEXT NOT NULL,
      scheduledFor TEXT NOT NULL,
      offsetDays INTEGER NOT NULL,
      notificationId TEXT,
      status TEXT NOT NULL,
      createdAt TEXT NOT NULL,
      FOREIGN KEY(itemId) REFERENCES items(id) ON DELETE CASCADE
    )
    ''',
  ];

  static const List<String> indexStatements = [
    'CREATE INDEX IF NOT EXISTS idx_items_date ON items(date)',
    'CREATE INDEX IF NOT EXISTS idx_items_categoryId ON items(categoryId)',
    'CREATE INDEX IF NOT EXISTS idx_items_assignedPersonId ON items(assignedPersonId)',
    'CREATE INDEX IF NOT EXISTS idx_items_status ON items(status)',
    'CREATE INDEX IF NOT EXISTS idx_attachments_itemId ON attachments(itemId)',
    'CREATE INDEX IF NOT EXISTS idx_reminders_itemId ON reminders(itemId)',
    'CREATE INDEX IF NOT EXISTS idx_reminders_scheduledFor ON reminders(scheduledFor)',
  ];
}
