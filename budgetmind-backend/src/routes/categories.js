const express = require('express');
const categoryController = require('../controllers/categoryController');
const { verifyJWT } = require('../middleware/auth');
const { validate } = require('../middleware/validation');

const router = express.Router();

router.use(verifyJWT);

router.get('/', categoryController.getCategories);
router.post('/', validate('createCategory'), categoryController.createCategory);
router.patch('/:categoryId', categoryController.updateCategory);
router.delete('/:categoryId', categoryController.deleteCategory);

module.exports = router;
