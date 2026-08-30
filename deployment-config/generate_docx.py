import os
import zipfile

def create_or_update_docx(docx_path, sections):
    content_types = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>'''

    rels = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>'''

    doc_body = ['''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">
  <w:body>''']

    doc_body.append('''
    <w:p>
      <w:pPr><w:jc w:val="center"/></w:pPr>
      <w:r><w:rPr><w:b/><w:sz w:val="48"/></w:rPr><w:t>BudgetMind Deployment &amp; Release Report</w:t></w:r>
    </w:p>
    <w:p><w:r><w:t></w:t></w:r></w:p>''')

    for heading, lines in sections:
        doc_body.append(f'''
    <w:p>
      <w:r><w:rPr><w:b/><w:sz w:val="32"/><w:color w:val="1F7A5C"/></w:rPr><w:t>{heading}</w:t></w:r>
    </w:p>''')
        for line in lines:
            escaped = line.replace('&', '&amp;').replace('<', '&lt;').replace('>', '&gt;')
            doc_body.append(f'''
    <w:p>
      <w:r><w:rPr><w:sz w:val="22"/></w:rPr><w:t>{escaped}</w:t></w:r>
    </w:p>''')
        doc_body.append('<w:p><w:r><w:t></w:t></w:r></w:p>')

    doc_body.append('''
    <w:sectPr>
      <w:pgSz w:w="12240" w:h="15840"/>
      <w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440"/>
    </w:sectPr>
  </w:body>
</w:document>''')

    document_xml = "".join(doc_body)

    os.makedirs(os.path.dirname(docx_path), exist_ok=True)
    with zipfile.ZipFile(docx_path, 'w', zipfile.ZIP_DEFLATED) as docx:
        docx.writestr('[Content_Types].xml', content_types)
        docx.writestr('_rels/.rels', rels)
        docx.writestr('word/document.xml', document_xml)

if __name__ == '__main__':
    sections = [
        ("1. Live Production Backend", [
            "Primary URL: https://budgetmind-fzyc.onrender.com",
            "Health Check Endpoint: https://budgetmind-fzyc.onrender.com/api/health",
            "Hosting Platform: Render Web Service (Node.js)",
            "Database: MongoDB Atlas Replica Set (cluster0.axnazwd.mongodb.net)",
            "Status: LIVE & HEALTHY (status: ok)"
        ]),
        ("2. GitHub Repository", [
            "Repository URL: https://github.com/kelvinprojects/budgetmind.git",
            "Branch: main",
            "Status: Initialized & Configured"
        ]),
        ("3. Signed Production APK", [
            "File Path: budgetmind-frontend/build/app/outputs/flutter-apk/app-release.apk",
            "File Size: 23.6 MB",
            "Package ID: com.kelvinprojects.budgetmind",
            "App Label: Budget Mind",
            "Signing Keystore: android/app/upload-keystore.jks",
            "Key Alias: upload",
            "Certificate Validity: Until 2054 (10,000 days)",
            "Status: VERIFIED & READY TO INSTALL"
        ]),
        ("4. Offline Caching & Background Sync", [
            "Local Storage: SQLite (sqflite)",
            "Tables: accounts, transactions, categories, budget_cycles, sync_queue",
            "Mutation Queue: Optimistic local writes with auto-sync on reconnect",
            "Status: IMPLEMENTED & INTEGRATED"
        ])
    ]
    create_or_update_docx(r"c:\Users\KELVIN\Downloads\budgetmind\deployment-config\details.docx", sections)
    print("details.docx finalized.")
