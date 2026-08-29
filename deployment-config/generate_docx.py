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
      <w:r><w:rPr><w:b/><w:sz w:val="48"/></w:rPr><w:t>BudgetMind Deployment Configuration Details</w:t></w:r>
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
        ("1. GitHub Repository", [
            "Repository URL: https://github.com/kelvinprojects/budgetmind.git",
            "Owner: kelvinprojects",
            "Project: budgetmind",
            "Status: Configured"
        ]),
        ("2. Backend Hosting Platform", [
            "Platform: Render (https://render.com)",
            "Account Status: Registered",
            "Deployment Mode: GitHub Web Service",
            "Status: Ready for deployment"
        ]),
        ("3. Database (MongoDB Atlas)", [
            "Cluster: cluster0.axnazwd.mongodb.net",
            "Database: budgetmind",
            "Replica Set Support: Native Atlas Replica Set (Supports session transactions)",
            "Status: Connection string configured"
        ]),
        ("4. Firebase Authentication", [
            "Project ID: budgetmind-kelvin",
            "Service Account: firebase-adminsdk-fbsvc@budgetmind-kelvin.iam.gserviceaccount.com",
            "Token Verification: Server-side admin.auth().verifyIdToken() active",
            "Status: Configured"
        ]),
        ("5. Android Release Signing", [
            "Keystore Path: android/app/upload-keystore.jks",
            "Key Alias: upload",
            "Configuration File: android/key.properties",
            "Status: Generation ready"
        ]),
        ("6. App Identity & Package", [
            "Display Name: Budget Mind",
            "Application ID: com.kelvinprojects.budgetmind",
            "Target: Android Release APK",
            "Status: Configured"
        ])
    ]
    create_or_update_docx(r"c:\Users\KELVIN\Downloads\budgetmind\deployment-config\details.docx", sections)
    print("details.docx fully updated.")
